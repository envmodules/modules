##########################################################################

# MODSCAN.TCL, modulefile scan and extra match search procedures
# Copyright (C) Modules Contributors
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 2 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <http://www.gnu.org/licenses/>.

##########################################################################

# optimized variant command for scan mode: init entry in ModuleVariant array
# to avoid variable being undefined when accessed during modulefile evaluation
# record variant definition in structure for extra match search or report
proc variant-sc {itrp args} {
   # parse args
   lassign [parseVariantCommandArgs {*}$args] name values defdflvalue\
      dflvalue isboolean

   # modulefile is evaluated once whatever the values its variants accept:
   # default value is the one that best represents what modulefile defines
   set value [expr {$defdflvalue ? $dflvalue : {}}]

   # remove duplicate possible values for boolean variant
   if {$isboolean} {
      set values {on off}
      if {$defdflvalue} {
         set dflvalue [expr {$dflvalue ? {on} : {off}}]
      }
   }

   recordScanModuleElt $name variant

   lappend ::g_scanModuleVariant([currentState modulename]) [list $name\
      $values $defdflvalue $dflvalue $isboolean]

   # instantiate variant in modulefile context
   reportDebug "Set variant on $itrp: ModuleVariant($name) = '$value'"
   $itrp eval set "{::ModuleVariant($name)}" "{$value}"
}

# Copy environment in a regular array for the scan evaluations to come, as
# each access to an element of env array costs far more. Another array holds
# the variables changed by current scan evaluation and their value.
proc initScanEnv {} {
   array set ::g_scanEnvInit [array get ::env]
   array set ::g_scanEnvChanged {}
}

# Drop copy of environment once a set of scan evaluations is over, as
# environment may be changed by an evaluation of another kind before the next
# scan evaluation
proc clearScanEnv {} {
   array unset ::g_scanEnvInit
}

# Set environment variable during a scan evaluation, to get its value known
# by the modulefile code evaluated afterward. Change is recorded to revert it
# once evaluation is over. Variable is set empty and flagged cleared when a
# load evaluation would have unset it, to get it seen as not defined by the
# modulefile commands that query it.
proc setScanEnvVar {var val {cleared 0}} {
   setState current_envvar $var
   if {![isEnvVarProtected $var]} {
      if {![info exists ::g_scanEnvInit]} {
         initScanEnv
      }
      # save cleared state variable has prior its first change
      if {![info exists ::g_scanEnvChanged($var)]} {
         set ::g_scanEnvCleared($var) [isEnvVarCleared $var]
      }
      set ::g_scanEnvChanged($var) $val
      set ::env($var) $val
      # an empty value means unsetting variable on Windows platform
      if {$cleared || ($val eq {} && [getState is_win])} {
         setEnvVarAsCleared $var
      } else {
         unsetEnvVarAsCleared $var
      }
   }
}

# Get value of environment variable during a scan evaluation without querying
# env array
proc getScanEnvVar {var} {
   if {[info exists ::g_scanEnvChanged($var)]} {
      return $::g_scanEnvChanged($var)
   }
   if {![info exists ::g_scanEnvInit]} {
      initScanEnv
   }
   if {[info exists ::g_scanEnvInit($var)]} {
      return $::g_scanEnvInit($var)
   }
}

# Test if environment variable is defined during a scan evaluation without
# querying env array. Copy of environment should already be made.
proc isScanEnvVarDefined {var} {
   return [expr {[info exists ::g_scanEnvChanged($var)] || [info exists\
      ::g_scanEnvInit($var)]}]
}

# Revert environment variable changes made by the scan evaluation that has
# just ended on interpreter itrp: a modulefile must not see what has been
# defined by the modulefiles evaluated before it
proc restoreScanEnv {itrp} {
   foreach var [array names ::g_scanEnvChanged] {
      if {[info exists ::g_scanEnvInit($var)]} {
         set ::env($var) $::g_scanEnvInit($var)
      } else {
         unset -nocomplain ::env($var)
         # this env entry is not removed from interp by the unset above and
         # a read attempt on it would raise a "no such variable" error
         ##nagelfar ignore Found constant
         interp eval $itrp [list unset -nocomplain ::env($var)]
      }
      if {$::g_scanEnvCleared($var)} {
         setEnvVarAsCleared $var
      } else {
         unsetEnvVarAsCleared $var
      }
   }
   array unset ::g_scanEnvChanged
   array unset ::g_scanEnvCleared
}

proc setenv-sc {args} {
   lassign [parseSetenvCommandArgs load set {*}$args] bhv var val

   recordScanModuleElt $var setenv envvar

   if {$bhv eq {set}} {
      setScanEnvVar $var $val
   } else {
      # indicate env var name to configured traces even if variable is not
      # set: command also has to be applied to the variables linked to it
      setState current_envvar $var
   }
   return {}
}

proc edit-path-sc {cmd args} {
   lassign [parsePathCommandArgs $cmd load noop {*}$args] separator allow_dup\
      idx_val ign_refcount val_set_is_delim glob_match bhv var path_list\
      priority

   recordScanModuleElt $var $cmd envvar

   if {$cmd in {append-path prepend-path}} {
      switch -- $var {
         MODULEPATH {
            # record MODULEPATH edition as "module use" command
            recordScanModuleUsePathList $path_list
         }
         PATH {
            # record directories where the commands provided by module are
            # searched. location designated by a relative or an empty
            # directory name depends on current working directory
            # unless the commands of module are already known from cache
            if {![getState scan_skip_cmd_dir 0]} {
               foreach dir $path_list {
                  if {[file pathtype $dir] eq {absolute}} {
                     recordScanModuleElt $dir cmd-dir
                  }
               }
            }
         }
      }
   }

   # value is computed with the rules of a load evaluation, from the elements
   # variable currently holds. reference counters and priorities recorded in
   # environment by loaded modules are not managed: each element counts once
   set val [getScanEnvVar $var]
   set isrefcount [expr {[getModshareVarName $var] ne {}}]
   # elements are added to the initial value configured for variable if it
   # is not defined yet. an empty initial value is an empty element
   if {$cmd ne {remove-path} && ![isScanEnvVarDefined $var] &&\
      [hasEnvVarInitValue $var]} {
      set val [envVarInitValue $var]
      if {$val eq {} && $isrefcount} {
         set countarr() 1
      }
   }
   # no element is counted for the variables without reference counter: like
   # on load evaluation an element is added even if already there
   if {$isrefcount} {
      foreach elt [split $val $separator] {
         set countarr($elt) 1
      }
   }
   set cleared 0
   if {$cmd eq {remove-path}} {
      set left_list [removeEltsFromPathValue $var $val $separator $path_list\
         $idx_val $glob_match $ign_refcount $isrefcount countarr elt_list]
      set val [join $left_list $separator]
      # variable is unset on load evaluation when no element remains
      set cleared [expr {![llength $left_list]}]
   } elseif {$cmd eq {prepend-path}} {
      set val [addEltsToPathValue $val $separator prepend [lreverse\
         $path_list] $allow_dup $ign_refcount $val_set_is_delim countarr]
   } else {
      set val [addEltsToPathValue $val $separator append $path_list\
         $allow_dup $ign_refcount $val_set_is_delim countarr]
   }
   setScanEnvVar $var $val $cleared
   return {}
}

proc pushenv-sc {var val} {
   recordScanModuleElt $var pushenv envvar

   setScanEnvVar $var $val
   return {}
}

proc unsetenv-sc {args} {
   lassign [parseUnsetenvCommandArgs load noop {*}$args] bhv var val

   recordScanModuleElt $var unsetenv envvar

   # variable is cleared like done on load evaluation: it stays defined not to
   # break its later reference in modulefile
   setScanEnvVar $var {} 1
   return {}
}

proc complete-sc {shell name body} {
   if {![string length $name]} {
      knerror "Invalid command name '$name'"
   }

   recordScanModuleElt $name complete
}

proc uncomplete-sc {name} {
   if {![string length $name]} {
      knerror "Invalid command name '$name'"
   }

   recordScanModuleElt $name uncomplete
}

# Record the command provided by an alias or a function on each shell its
# definition applies to. Only the shells of supported_list are retained.
proc recordScanShellCmd {name shell_list supported_list} {
   foreach shell $shell_list {
      if {$shell in $supported_list} {
         recordScanModuleElt [list $name $shell] shell-cmd
      }
   }
}

# An alias is a command provided by module on the shells able to define it
# and to run it from the module shell function
proc set-alias-sc {args} {
   lassign [parseShellDefCommandArgs set-alias {*}$args] name body\
      shell_list
   recordScanModuleElt $name set-alias
   recordScanShellCmd $name $shell_list {sh bash ksh zsh csh tcsh fish pwsh\
      rc}
}

proc unset-alias-sc {alias} {
   recordScanModuleElt $alias unset-alias
}

proc set-function-sc {args} {
   lassign [parseShellDefCommandArgs set-function {*}$args] name body\
      shell_list
   recordScanModuleElt $name set-function
   recordScanShellCmd $name $shell_list {sh bash ksh zsh fish pwsh rc}
}

proc unset-function-sc {function} {
   recordScanModuleElt $function unset-function
}

proc chdir-sc {dir} {
   recordScanModuleElt $dir chdir
}

proc umask-sc {value} {
   recordScanModuleElt $value umask
}

proc family-sc {name} {
   if {![string length $name] || ![regexp {^[A-Za-z0-9_]*$} $name]} {
      knerror "Invalid family name '$name'"
   }
   recordScanModuleElt $name family provided-alias
}

proc extensions-sc {args} {
   if {![llength $args]} {
      knerror {No module specified in argument}
   }
   set elt_list [list provide]
   if {![getConf info_extension]} {
      lappend elt_list provided-alias
   }
   foreach alias $args {
      recordScanModuleElt $alias {*}$elt_list
   }
}

proc provide-sc {args} {
   if {![llength $args]} {
      knerror {No module specified in argument}
   }
   foreach alias $args {
      recordScanModuleElt $alias provide provided-alias
   }
}

proc prereq-sc {args} {
   lassign [parsePrereqCommandArgs prereq {*}$args] tag_list modulepath_list\
      optional opt_list modspec_list

   foreach modspec $modspec_list {
      recordScanModuleElt $modspec prereq prereq-any depends-on-any require
   }
}

proc prereq-all-sc {args} {
   lassign [parsePrereqCommandArgs prereq-all {*}$args] tag_list\
      modulepath_list optional opt_list modspec_list

   foreach modspec $modspec_list {
      recordScanModuleElt $modspec prereq-all depends-on require
   }
}

proc always-load-sc {args} {
   lassign [parsePrereqCommandArgs always-load {*}$args] tag_list\
      modulepath_list optional opt_list modspec_list

   foreach modspec $modspec_list {
      recordScanModuleElt $modspec always-load require
   }
}

proc conflict-sc {args} {
   foreach modspec [parseModuleSpecification 0 0 0 0 {*}$args] {
      recordScanModuleElt $modspec conflict incompat
   }
}

proc module-sc {command args} {
   lassign [parseModuleCommandName $command help] command cmdvalid cmdempty
   # ignore sub-commands that do not either load or unload
   if {$command in {load load-any switch try-load unload use}} {
      # parse options to distinguish them from module version spec
      lassign [parseModuleCommandArgs 0 $command 0 0 {*}$args]\
         show_oneperline show_mtime show_filter search_filter search_match\
         dump_state addpath_pos not_req only_deps tag_list args
      set modspeclist [parseModuleSpecification 0 0 0 0 {*}$args]

      # no require/incompat extra specifier alias if --not-req option is set
      if {$not_req} {
         set xtaliasinc {}
         set xtaliasreq {}
      } else {
         set xtaliasinc [list incompat]
         set xtaliasreq [list require]
      }

      if {$command eq {switch}} {
         # distinguish switched-off module spec from switched-on
         # ignore command without or with too much argument
         switch -- [llength $modspeclist] {
            {1} {
               # no switched-off module with one-arg form
               recordScanModuleElt $modspeclist switch switch-on\
                  {*}$xtaliasreq
            }
            {2} {
               lassign $modspeclist swoffarg swonarg
               recordScanModuleElt $swoffarg switch switch-off {*}$xtaliasinc
               recordScanModuleElt $swonarg switch switch-on {*}$xtaliasreq
            }
         }
      } elseif {$command eq {use}} {
         recordScanModuleUsePathList $modspeclist
      } else {
         set xtalias [expr {$command eq {unload} ? $xtaliasinc : $xtaliasreq}]
         # record each module spec
         foreach modspec $modspeclist {
            recordScanModuleElt $modspec $command {*}$xtalias
         }
      }
   }
}

proc recordScanModuleUsePathList {path_list} {
   foreach path $path_list {
      set resolved_abs_path [getAbsolutePath [resolvStringWithEnv $path]]
      recordScanModuleElt $resolved_abs_path use
   }
}

proc recordScanModuleElt {name args} {
   recordModuleElt [currentState modulename] [currentState modulepath] $name\
      {*}$args
}

# Record that module mod of modulepath modpath defines name for each element
# kind listed in args. Also used to record what is known from cache file
# without evaluating modulefile.
proc recordModuleElt {mod modpath name args} {
   if {![info exists ::g_scanModuleElt]} {
      set ::g_scanModuleElt [dict create]
   }
   foreach elt $args {
      if {![dict exists $::g_scanModuleElt $modpath $elt $name]} {
         dict set ::g_scanModuleElt $modpath $elt $name [list $mod]
      } else {
         # withdraw list from dict prior appending to it: list is this way
         # not shared anymore and is updated in place rather than copied
         set mod_list [dict get $::g_scanModuleElt $modpath $elt $name]
         dict set ::g_scanModuleElt $modpath $elt $name {}
         lappend mod_list $mod
         dict set ::g_scanModuleElt $modpath $elt $name $mod_list
      }
      reportDebug "Module $mod defines $elt:$name"
   }
}

proc getScanModuleElt {modpath elt} {
   if {[info exists ::g_scanModuleElt]} {
      if {[dict exists $::g_scanModuleElt $modpath $elt]} {
         return [dict get $::g_scanModuleElt $modpath $elt]
      }
   }
}

# Raise error if name cannot be the name of a command searched by shell in
# the directories of PATH
proc checkCmdName {name} {
   # leading ~ is expanded into a home directory by shells. it is tested
   # first, as file commands of Tcl 8 expand it too. comma and colon are
   # separators in the cmd extra specifier a command is searched with
   if {[string index $name 0] in {{} - ~} || [file tail $name] ne $name ||\
      [string match {*[,:]*} $name]} {
      knerror "Invalid command name '$name'"
   }
}

# Test if directory contains a file that current user can run by typing name
proc isCmdInDirectory {dir name} {
   set fpath $dir/$name
   # a directory is often shared by several modulefiles and modulepaths
   if {![info exists ::g_cmdInDirectory($fpath)]} {
      set ::g_cmdInDirectory($fpath) [expr {[file isfile $fpath] && [file\
         executable $fpath]}]
   }
   return $::g_cmdInDirectory($fpath)
}

# Get modules of modpath providing command name: those defining it as a shell
# alias or function and those adding to PATH a directory that contains it.
# Directories are analyzed here rather during scan evaluation: only the
# searches querying a command pay for file tests
proc getModProvidingCmd {modpath name} {
   set mod_list [list]
   set shell_cmd [list $name [getState shell]]
   if {[dict exists $::g_scanModuleElt $modpath shell-cmd $shell_cmd]} {
      lappend mod_list {*}[dict get $::g_scanModuleElt $modpath shell-cmd\
         $shell_cmd]
   }
   if {[dict exists $::g_scanModuleElt $modpath cmd-dir]} {
      dict for {dir dir_mod_list} [dict get $::g_scanModuleElt $modpath\
         cmd-dir] {
         if {[isCmdInDirectory $dir $name]} {
            lappend mod_list {*}$dir_mod_list
         }
      }
   }
   # modules whose commands are known from cache file: their records are
   # searched here rather being copied in scan structure, as a module may
   # provide hundreds of commands and only the names searched are of interest
   if {[info exists ::g_staticCmdModule($modpath)]} {
      foreach mod $::g_staticCmdModule($modpath) {
         if {[isCmdInModuleStaticElt $modpath $mod $name]} {
            lappend mod_list $mod
         }
      }
   }
   return $mod_list
}

# Test if command name is part of the commands recorded in cache file of
# modpath for module mod
proc isCmdInModuleStaticElt {modpath mod name} {
   # commands anyone can execute
   if {$name in [getCacheModuleStaticElt $modpath $mod cmd]} {
      return 1
   }
   # commands only some users can execute: file is tested if name is among
   # those recorded for a directory
   foreach {dir dir_cmd_list} [getCacheModuleStaticElt $modpath $mod\
      limited-cmd] {
      if {$name in $dir_cmd_list && [isCmdInDirectory $dir $name]} {
         return 1
      }
   }
   # directories only some users can access: their content is not recorded
   foreach dir [getCacheModuleStaticElt $modpath $mod limited-cmd-dir] {
      if {[isCmdInDirectory $dir $name]} {
         return 1
      }
   }
   return 0
}

# test given variant specification matches what scanned module defines
proc doesModVariantMatch {mod pvrlist} {
   set ret 1
   if {[info exists ::g_scanModuleVariant($mod)]} {
      foreach availvr $::g_scanModuleVariant($mod) {
         set availvrarr([lindex $availvr 0]) [lindex $availvr 1]
         set availvrisbool([lindex $availvr 0]) [lindex $availvr 4]
      }
   }
   # no match if a specified variant is not found among module variants or
   # if the value is not available
   foreach pvr $pvrlist {
      set pvrvallist [lassign $pvr vrname pvrnot pvrisbool]
      # check at least one variant value from specification matches defined
      # available variant values
      set one_vrval_match 0
      foreach pvrval $pvrvallist {
         # if variant is a boolean, specified value should be a boolean too
         # any value accepted for free-value variant
         if {[info exists availvrarr($vrname)] && (($pvrisbool &&\
            $availvrisbool($vrname)) || (!$availvrisbool($vrname) &&\
            (![llength $availvrarr($vrname)] || $pvrval in\
            $availvrarr($vrname))))} {
            set one_vrval_match 1
            break
         }
      }
      # toggle result if negation set for this pattern
      if {$pvrnot} {
         set one_vrval_match [expr {!$one_vrval_match}]
      }
      if {!$one_vrval_match} {
         set ret 0
         break
      }
   }
   return $ret
}

# test given tag specification matches tags defined over module
proc doesModTagMatch {mod modfile ptaglist} {
   set ret 1
   foreach ptag $ptaglist {
      set namelist [lassign $ptag elt pnot]
      # check if at least one tag name from specifier value is applied on mod
      set one_name_match 0
      foreach name $namelist {
         if {[isModuleTagged $mod $name 1 $modfile]} {
            set one_name_match 1
            break
         }
      }
      # toggle result if negation set for this pattern
      if {$pnot} {
         set one_name_match [expr {!$one_name_match}]
      }
      # no tag name from specifier match mod mean no match on extra query
      if {!$one_name_match} {
         set ret 0
         break
      }
   }
   return $ret
}

# collect list of modules matching all extra specifier criteria
proc getModMatchingExtraSpec {modpath pxtlist} {
   set res [list]
   if {[info exists ::g_scanModuleElt] && [dict exists $::g_scanModuleElt\
      $modpath]} {
      foreach pxt $pxtlist {
         set namelist [lassign $pxt elt pnot]
         set one_crit_res [list]
         foreach name $namelist {
            if {$elt in {require incompat load unload prereq conflict\
               prereq-all prereq-any depends-on depends-on-any always-load\
               load-any try-load switch switch-on switch-off}} {
               if {[dict exists $::g_scanModuleElt $modpath $elt]} {
                  foreach {modspec values} [dict get $::g_scanModuleElt\
                     $modpath $elt] {
                     # modEq proc has been initialized in getModules phase #2
                     if {[modEq $modspec $name eqstart 1 5 1]} {
                        # possible duplicate module entry in result list
                        lappend one_crit_res {*}[dict get $::g_scanModuleElt\
                           $modpath $elt $modspec]
                     }
                  }
               }
            } elseif {$elt eq {cmd}} {
               # possible duplicate module entry in result list
               lappend one_crit_res {*}[getModProvidingCmd $modpath $name]
            } else {
               # get mods matching one value of one extra specifier criterion
               if {[dict exists $::g_scanModuleElt $modpath $elt $name]} {
                  lappend one_crit_res {*}[dict get $::g_scanModuleElt\
                     $modpath $elt $name]
               }
            }
         }
         # result is all other modules if negation set for this pattern
         if {$pnot} {
            set modpath_mod_list [dict get $::g_scanModuleElt $modpath all\
               modulename]
            lassign [getDiffBetweenList $modpath_mod_list $one_crit_res]\
               one_crit_res
         }
         lappend all_crit_res $one_crit_res
         # no match on one criterion means no match globally, no need to test
         # further criteria
         if {![llength $one_crit_res]} {
            break
         }
      }
      # matching modules are those found in every criteria result
      set res [getIntersectBetweenList {*}$all_crit_res]
   }
   return $res
}

# determine if current module search requires an extra match search
proc isExtraMatchSearchRequired {mod} {
   # an extra match search is required if not currently inhibited and:
   # * variant or provided-alias should be reported in output
   # * mod specification contains variant during avail/paths/whatis
   # * mod specification contains extra specifier during avail/paths/whatis
   return [expr {![getState inhibit_ems 0] && ([isEltInReport variant 0] ||\
      [isEltInReport provided-alias 0] || (([llength\
      [getVariantListFromVersSpec $mod]] || [llength\
      [getExtraListFromVersSpec $mod]]) && [currentState commandname] in\
      {avail paths whatis spider}))}]
}

proc insertProvidedAliases {modpath res_arrname} {
   upvar $res_arrname found_list
   foreach {alias target_mod} [getScanModuleElt $modpath provided-alias] {
      if {![info exists found_list($alias)]} {
         ##nagelfar ignore Found constant
         set found_list($alias) [list alias $target_mod]
      }
   }
}

# Get the static elements that are enough to answer search query mod, which
# modulefiles may have recorded in cache file. Returns an empty list if query
# requires something only known through the scan evaluation of modulefiles.
proc getStaticEltAnsweringSearch {mod} {
   if {[isEltInReport variant 0] || [isEltInReport provided-alias 0] ||\
      [llength [getVariantListFromVersSpec $mod]]} {
      return {}
   }
   set elt_list [list]
   foreach spec_xt [getExtraListFromVersSpec $mod] {
      switch -- [lindex $spec_xt 0] {
         cmd {
            lappend elt_list cmd shell-cmd
         }
         use {
            lappend elt_list use
         }
         tag {
            # tags are not defined by modulefiles
         }
         default {
            return {}
         }
      }
   }
   # modulepaths enabled by modulefiles are collected along with result
   if {[getState ems_collect_use 0]} {
      lappend elt_list use
   }
   return $elt_list
}

# Record what is known from cache file for the static elements elt_list of
# module mod, like its scan evaluation would have done. modulename element
# designates the record of the module itself, which any evaluation makes
proc recordModuleStaticElt {modpath mod elt_list} {
   foreach elt $elt_list {
      # several searches may be performed on the same modulepath
      if {[info exists ::g_staticEltRecorded($modpath:$mod:$elt)]} {
         continue
      }
      set ::g_staticEltRecorded($modpath:$mod:$elt) 1
      switch -- $elt {
         cmd {
            # command names are looked up in cache records when filtering
            lappend ::g_staticCmdModule($modpath) $mod
         }
         shell-cmd {
            foreach {shell_list name} [getCacheModuleStaticElt $modpath\
               $mod shell-cmd] {
               if {[getState shell] in $shell_list} {
                  recordModuleElt $mod $modpath [list $name [getState\
                     shell]] shell-cmd
               }
            }
         }
         use {
            foreach path [getCacheModuleStaticElt $modpath $mod use] {
               recordModuleElt $mod $modpath $path use
            }
         }
         modulename {
            # know all modules for negation pattern search
            recordModuleElt $mod $modpath modulename all
         }
      }
   }
}

# scan modulefiles from currently being built module search result if extra
# match search is needed
proc scanExtraMatchSearch {modpath mod res_arrname} {
   upvar $res_arrname found_list

   # elements recorded in cache file of modulepath may save the evaluation of
   # the modulefiles this cache file describes
   set needed_elt_list [getStaticEltAnsweringSearch $mod]
   lassign [getDiffBetweenList $needed_elt_list [getCacheStaticEltList\
      $modpath]] missing_elt_list
   set static_search [expr {[llength $needed_elt_list] && ![llength\
      $missing_elt_list]}]
   # commands found in directories may be recorded without the other elements
   # needed: modulefiles are then evaluated to get these elements, but
   # directories are not analyzed
   set static_cmd [expr {{cmd} in $needed_elt_list && {cmd} ni\
      $missing_elt_list}]

   # disable error reporting to avoid modulefile errors (not coping with
   # scan evaluation for instance) to pollute result
   inhibitErrorReport
   # evaluate all modules found in scan mode to gather content information
   lappendState mode scan

   foreach elt [array names found_list] {
      switch -- [lindex $found_list($elt) 0] {
         modulefile - virtual {
            set modfile [lindex $found_list($elt) 2]
            # fully forbidden modulefile is neither evaluated nor known from
            # cache file. its static elements are recorded there, as rc files
            # may forbid a module for some users or for some time only
            if {[isModuleTagged $elt forbidden 0 $modfile]} {
               continue
            }
            set in_cache [isCacheModuleStatic $modpath $elt]
            if {$static_search && $in_cache} {
               # module is not evaluated: the elements needed are taken from
               # cache file and module is recorded like an evaluation does
               recordModuleStaticElt $modpath $elt [list {*}$needed_elt_list\
                  modulename]
            } elseif {$static_cmd && $in_cache} {
               # commands of module are taken from cache file. module is
               # evaluated to get its aliases and functions, without
               # recording the directories it adds to PATH
               recordModuleStaticElt $modpath $elt [list cmd]
               setState scan_skip_cmd_dir 1
               ##nagelfar ignore Suspicious variable name
               execute-modulefile $modfile $elt $elt $elt 0 0 0 $modpath
               unsetState scan_skip_cmd_dir
            } else {
               ##nagelfar ignore Suspicious variable name
               execute-modulefile $modfile $elt $elt $elt 0 0 0 $modpath
            }
         }
      }
   }

   lpopState mode
   clearScanEnv
   uninhibitErrorReport
}

# perform extra match search on currently being built module search result
proc filterExtraMatchSearch {modpath mod res_arrname versmod_arrname} {
   # link to variables/arrays from upper context
   upvar $res_arrname found_list
   upvar $versmod_arrname versmod_list

   # get extra match query properties
   set spec_vr_list [getVariantListFromVersSpec $mod]
   set check_variant [llength $spec_vr_list]
   lassign [getSplitExtraListFromVersSpec $mod] spec_tag_list spec_xt_list
   set check_extra [llength $spec_xt_list]
   set check_tag [llength $spec_tag_list]
   set filter_res [expr {$check_variant || $check_extra || $check_tag}]

   set unset_list {}
   set keep_list {}
   foreach elt [array names found_list] {
      if {$check_tag} {
         collectModuleTags $elt
      }

      # unset elements that do not match extra query
      if {$filter_res} {
         switch -- [lindex $found_list($elt) 0] {
            alias {
               # module alias does not hold properties to match extra query
               lappend unset_list $elt
            }
            modulefile - virtual {
               if {$check_variant && ![doesModVariantMatch $elt\
                  $spec_vr_list]} {
                  lappend unset_list $elt
               } elseif {$check_tag && ![doesModTagMatch $elt [lindex\
                  $found_list($elt) 2] $spec_tag_list]} {
                  lappend unset_list $elt
               } elseif {$check_extra} {
                  # know currently retained modules to later compute those
                  # to withdrawn
                  lappend keep_list $elt
               }
            }
         }
      }
   }

   if {$check_tag} {
      # indicate tags have been collected for this modulepath
      lappendState tags_collected_in $modpath
   }

   # get list of modules matching extra specifiers to determine those to not
   # matching that need to be withdrawn from result
   if {$check_extra} {
      set extra_keep_list [getModMatchingExtraSpec $modpath $spec_xt_list]
      lassign [getDiffBetweenList $keep_list $extra_keep_list]\
         extra_unset_list
      lappend unset_list {*}$extra_unset_list
   }

   # unset marked elements
   foreach elt $unset_list {
      unset found_list($elt)
      # also unset any symbolic version pointing to unset elt
      if {[info exists versmod_list($elt)]} {
         set eltsym_list $versmod_list($elt)
         for {set i 0} {$i < [llength $eltsym_list]} {incr i} {
            set eltsym [lindex $eltsym_list $i]
            # getModules phase #2 may have already withdrawn symbol
            if {[info exists found_list($eltsym)]} {
               unset found_list($eltsym)
            }
            # also unset symbolic version applying to dir name if removing
            # default symbol
            if {[file tail $eltsym] eq {default}} {
               set eltdir [file dirname $eltsym]
               if {[info exists versmod_list($eltdir)]} {
                  lappend eltsym_list {*}$versmod_list($eltdir)
               }
            }
         }
      }
   }
}

# ;;; Local Variables:
# ;;; Mode: tcl-mode
# ;;; tcl-indent-level: 3
# ;;; tcl-continued-indent-level: 3
# ;;; indent-tabs-mode: nil
# ;;; End:
# vim:set tabstop=3 shiftwidth=3 expandtab autoindent:
