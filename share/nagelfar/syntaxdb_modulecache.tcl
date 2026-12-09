#
# SYNTAXDB_MODULECACHE.tcl, Nagelfar syntax database to lint modulecaches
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

lappend ::knownCommands {*}{
modulefile-content
modulerc-content
modulefile-invalid
limited-access-file
limited-access-directory
static-elements
virtual-module
modulefile-cmd
limited-access-cmd
limited-access-cmd-directory
modulefile-shell-cmd
modulefile-use
}

# syntax
set ::syntax(modulefile-content) 4
set ::syntax(modulerc-content) 3
set ::syntax(modulefile-invalid) 3
set ::syntax(limited-access-file) 1
set ::syntax(limited-access-directory) 1
set ::syntax(static-elements) 1
set ::syntax(virtual-module) 1
set ::syntax(modulefile-cmd) 2
# directory and command name list pairs
set ::syntax(limited-access-cmd) {x x x x*}
set ::syntax(limited-access-cmd-directory) 2
# shell list and command name pairs
set ::syntax(modulefile-shell-cmd) {x x x x*}
set ::syntax(modulefile-use) 2

# vim:set tabstop=3 shiftwidth=3 expandtab autoindent:
