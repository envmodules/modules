# code shared by the modulefiles of licensed products. "product" variable has
# to be set prior sourcing this file

# procedures are already there if provided by siteconfig.tcl
if {[info commands licenseInfo] eq {}} {
   source /path/to/licenses/licenses.tcl
}

set server [licenseServer $product]
set slurm_license [licenseInfo $product slurm]

if {[module-info mode load]} {
   if {$server eq {}} {
      reportError "No '$product' license is available for your groups"
      break
   }
   set slurm_check [slurmLicenseCheck $product]
   if {$slurm_check ne {off} && [isSlurmLicenseMissing $product]} {
      set msg "This job did not request the '$slurm_license' Slurm license
Submit it with option: --licenses=[slurmLicenseRequest $product]
Or load module first, then use sbatch-licenses or srun-licenses alias"
      if {$slurm_check eq {warn}} {
         reportWarning $msg
      } else {
         reportError $msg
         break
      }
   }
}

# this module provides the aliases requesting Slurm licenses and sets when
# license server is queried, which is checked below
prereq licenses

if {[module-info mode load] && [isLicenseQueried load]} {
   set status [licenseStatus $product]
   if {[isLicenseExhausted $product $status]} {
      reportWarning "No '$product' license left\n$status"
   } elseif {$status ne {}} {
      report $status
   }
}

if {[module-info mode help]} {
   if {$server eq {}} {
      module-help "No '$product' license is available for your groups"
   } else {
      module-help "License server: $server"
      if {[isLicenseQueried help]} {
         set status [licenseStatus $product]
         if {$status ne {}} {
            module-help $status
         }
      }
   }
   if {$slurm_license ne {}} {
      module-help "Submit jobs with option: --licenses=$slurm_license"
   }
}

setenv [licenseInfo $product variable] $server
if {$slurm_license ne {}} {
   append-path -d , SITE_SLURM_LICENSES $slurm_license
}
