#
# siteconfig.tcl - Site specific configuration script exposing additional
#   procedures and variables to the modulefile and modulerc evaluation
#   contexts
#
# Author: Xavier Delaruelle <xavier.delaruelle@cea.fr>
# Compatibility: Modules v5.2+
#
# Installation: put this file in the 'etc' directory of your Modules
#   installation. Refer to the "Site-specific configuration" section in the
#   module(1) man page to get this location.

# Define here site-specific procedures that should be exposed to modulefile
# and modulerc interpreter contexts
# *Beware* not to override an existing procedure of modulecmd.tcl script
proc mysiteproc {} {
   return sitevalue
}

# modulefile commands have to be run through the interpreter of the currently
# evaluated modulefile to be reverted when module is unloaded
proc mysitesetenv {name value} {
   interp eval [getCurrentModfileInterpName] [list setenv SITE_$name $value]
}

# list commands to expose, each followed by the procedure it executes
set modulefile_extra_cmds {
   mysiteproc mysiteproc
   mysitesetenv mysitesetenv
}
set modulerc_extra_cmds {mysiteproc mysiteproc}

# list variables to expose, each followed by its value
set modulefile_extra_vars {mysitevar sitevarvalue}
set modulerc_extra_vars {mysitevar sitevarvalue}

# vim:set tabstop=3 shiftwidth=3 expandtab autoindent:
