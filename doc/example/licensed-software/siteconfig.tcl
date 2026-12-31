source /path/to/licenses/licenses.tcl

foreach cmd {licenseInfo licenseServer licenseStatus isSlurmLicenseMissing
   slurmLicenseRequest slurmLicenseCheck isLicenseExhausted
   isLicenseQueried} {
   lappend modulefile_extra_cmds $cmd $cmd
}
