# licensed products of the site. for each of them:
#  variable     environment variable pointing to the license server
#  servers      server for each user group, first match is retained. "default"
#               is for users in none of the other groups
#  manager      kind of license server, defined in site_license_query (server
#               is not queried if not set)
#  feature      feature name on the license server (product name if not set)
#  slurm        license name declared in Slurm (no Slurm check if not set)
#  slurm_check  supersedes site_slurm_check for this product
set ::site_licenses {
   foo {
      variable FOO_LICENSE_FILE
      servers {
         chem    27000@lic-chem.example.com
         default 27000@lic.example.com
      }
      manager flexlm
      feature FOO_SOLVER
      slurm foo
   }
   bar {
      variable BAR_LICENSE
      servers {default 5053@lic.example.com}
      manager rlm
      slurm bar@flexdb
      slurm_check warn
   }
}

# loading a module in a job that did not request its Slurm license: "fail",
# "warn" or "off"
set ::site_slurm_check fail

# how to query each kind of license server:
#  command    command to run. %s is replaced by server, %f by feature
#  usage      regular expression matching the output lines to report. all
#             lines are reported if none matches
#  exhausted  regular expression matching a usage line when no token is left
set ::site_license_query {
   flexlm {
      command {timeout 5 lmutil lmstat -c %s -f %f}
      usage {^Users of .*}
      exhausted "Total of ([0-9]+) license.* issued; +Total of \\1 license"
   }
   rlm {
      command {timeout 5 rlmutil rlmstat -avail -c %s -p %f}
      usage {^.* available: .*}
      exhausted {available: 0}
   }
}

# is license server queried when licensed modules are loaded and when their
# help is displayed. users can supersede it with the variants of "licenses"
# module
set ::site_license_query_on {load 0 help 1}

# These procedures only return values. Environment is changed by modulefiles,
# as setenv and similar commands only adapt to load or unload there.

# get a property of a product, or default value if not set
proc licenseInfo {product property {default {}}} {
   if {![dict exists $::site_licenses $product]} {
      error "Product '$product' is not defined in licenses.tcl"
   }
   if {[dict exists $::site_licenses $product $property]} {
      return [dict get $::site_licenses $product $property]
   }
   return $default
}

# get license server for current user, empty if user has access to none
proc licenseServer {product} {
   dict for {group server} [licenseInfo $product servers] {
      if {$group eq {default}} {
         set default_server $server
      } elseif {[module-info usergroups $group]} {
         return $server
      }
   }
   return [expr {[info exists default_server] ? $default_server : {}}]
}

# get how to query the license server of a product, empty if not set
proc licenseQuery {product} {
   set manager [licenseInfo $product manager]
   if {$manager eq {}} {
      return {}
   }
   if {![dict exists $::site_license_query $manager]} {
      error "License manager '$manager' is not defined in licenses.tcl"
   }
   return [dict get $::site_license_query $manager]
}

# get token usage from license server, empty if there is no way to query it
proc licenseStatus {product} {
   set query [licenseQuery $product]
   if {$query eq {}} {
      return {}
   }
   set feature [licenseInfo $product feature $product]
   set submap [list %s [licenseServer $product] %f $feature]
   set cmd {}
   foreach arg [dict get $query command] {
      lappend cmd [string map $submap $arg]
   }
   if {[catch {exec {*}$cmd 2>@1} out]} {
      set out "License server cannot be queried\n$out"
   }
   set usage [regexp -all -inline -line [dict get $query usage] $out]
   return [expr {[llength $usage] ? [join $usage "\n"] : $out}]
}

# are all the tokens in use according to the status got for a product
proc isLicenseExhausted {product status} {
   if {$status eq {}} {
      return 0
   }
   set query [licenseQuery $product]
   # a feature may be served by several pools
   foreach line [split $status "\n"] {
      if {![regexp [dict get $query exhausted] $line]} {
         return 0
      }
   }
   return 1
}

# should license server be queried on given mode: variable set by "licenses"
# module if loaded or site default
proc isLicenseQueried {mode} {
   set var SITE_LICENSE_QUERY_ON_[string toupper $mode]
   if {[info exists ::env($var)]} {
      return [string is true -strict $::env($var)]
   }
   return [dict get $::site_license_query_on $mode]
}

# is Slurm license of product missing from the request of current job? always
# false outside of a job. SLURMD_NODENAME is tested as the shell started by
# salloc has SLURM_JOB_ID set but not SLURM_JOB_LICENSES
proc isSlurmLicenseMissing {product} {
   set name [licenseInfo $product slurm]
   if {$name eq {} || ![info exists ::env(SLURMD_NODENAME)]} {
      return 0
   }
   if {[info exists ::env(SLURM_JOB_LICENSES)]} {
      foreach requested [split $::env(SLURM_JOB_LICENSES) ,|] {
         if {[regsub {:[0-9]+} $requested {}] eq $name} {
            return 0
         }
      }
   }
   return 1
}

# get value to pass to --licenses to add product to the request of current
# job. last --licenses option supersedes the others, so all names have to be
# there
proc slurmLicenseRequest {product} {
   set request [licenseInfo $product slurm]
   if {[info exists ::env(SLURM_JOB_LICENSES)]} {
      set request $::env(SLURM_JOB_LICENSES),$request
   }
   return $request
}

# get what to do if Slurm license is missing
proc slurmLicenseCheck {product} {
   return [licenseInfo $product slurm_check $::site_slurm_check]
}
