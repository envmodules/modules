#
# siteconfig-hook.tcl - Site specific configuration code exposing to
#   modulefiles a variable whose value depends on the evaluated module
#
# Author: Xavier Delaruelle <xavier.delaruelle@cea.fr>
# Compatibility: Modules v5.7+
#
# Installation: add this code to the siteconfig.tcl file of your Modules
#   installation. Refer to the "Site-specific configuration" section in the
#   module(1) man page to get this location.

# define approot variable in the interpreter of the modulefile about to be
# evaluated
proc exposeAppRoot {modfile modname modnamevr modspec mode requested} {
   set approot /path/to/apps/$modname
   interp eval [getCurrentModfileInterpName] [list set approot $approot]
}
add-hook before-modulefile-eval exposeAppRoot

# vim:set tabstop=3 shiftwidth=3 expandtab autoindent:
