.. _modulecmd(1):

modulecmd
=========

SYNOPSIS
--------

**modulecmd** *shell* [*switches*] [*sub-command* [*sub-command-args*]]

DESCRIPTION
-----------

The :command:`modulecmd` command is a generic wrapper pointing to Modules
execution engine :command:`modulecmd.tcl`.

The :command:`modulecmd.tcl` command is the low-level execution engine of the
Environment Modules system. It is responsible for evaluating modulefile
logic and emitting shell-specific commands that modify the user's
environment.

Unlike the user-facing :command:`module` command, :command:`modulecmd.tcl`
does not directly alter the environment. Instead, it writes shell code to
standard output, which must be evaluated by the calling shell.

The :command:`module` shell function or wrapper script invokes
:command:`modulecmd.tcl` internally and evaluates its output to apply
environment changes.

The following shells are supported: sh, csh, tcsh, bash, ksh, zsh, fish, cmd,
pwsh, nu, xonsh, elvish, rc, python, perl, ruby, groovy, tcl, cmake, r and
lisp. In addition, ``json`` can be specified as *shell* to get a description
of the environment changes rather than code (see `JSON output`_ section).

See the :ref:`modulecmd startup`, :ref:`command line switches` and
:ref:`module sub-commands` sections in the :ref:`module(1)` man page.

Direct invocation of :command:`modulecmd` is primarily intended for debugging
and advanced usage. End users should normally use the :command:`module`
command instead.

.. _JSON output:

JSON OUTPUT
-----------

When *shell* is ``json``, :command:`modulecmd.tcl` writes to standard output a
structured description of the environment changes. It enables any program to
apply or analyze these changes without having to evaluate shell code.

Output is made of one JSON object per line. Each object describes an operation,
named by its ``op`` key. Operations have to be applied in the order they are
output.

+--------------------+---------------------------+----------------------------------+
| ``op``             | Other keys                | Operation                        |
+====================+===========================+==================================+
| ``setenv``         | ``name``, ``value``       | Set environment variable         |
+--------------------+---------------------------+----------------------------------+
| ``unsetenv``       | ``name``                  | Unset environment variable       |
+--------------------+---------------------------+----------------------------------+
| ``set-alias``      | ``name``, ``value`` and   | Define shell alias, only for     |
|                    | optionally ``shells``     | ``shells`` if set                |
+--------------------+---------------------------+----------------------------------+
| ``unset-alias``    | ``name``                  | Remove shell alias               |
+--------------------+---------------------------+----------------------------------+
| ``set-function``   | ``name``, ``body`` and    | Define shell function, only for  |
|                    | optionally ``shells``     | ``shells`` if set                |
+--------------------+---------------------------+----------------------------------+
| ``unset-function`` | ``name``                  | Remove shell function            |
+--------------------+---------------------------+----------------------------------+
| ``complete``       | ``name``, ``shell``,      | Define completion of command     |
|                    | ``body``                  | ``name`` for ``shell``           |
+--------------------+---------------------------+----------------------------------+
| ``uncomplete``     | ``name``                  | Remove completion of command     |
+--------------------+---------------------------+----------------------------------+
| ``chdir``          | ``path``                  | Change current working directory |
+--------------------+---------------------------+----------------------------------+
| ``umask``          | ``value``                 | Set file mode creation mask, an  |
|                    |                           | octal number                     |
+--------------------+---------------------------+----------------------------------+
| ``xrdb-merge``     | ``command`` and either    | Run ``xrdb`` command to merge a  |
|                    | ``file`` or ``input``     | file or a string                 |
+--------------------+---------------------------+----------------------------------+
| ``puts``           | ``text``                  | Content sent to stdout by a      |
|                    |                           | modulefile                       |
+--------------------+---------------------------+----------------------------------+
| ``exec-cmd``       | ``command``, ``args``     | Run command, once the other      |
|                    |                           | changes are applied              |
+--------------------+---------------------------+----------------------------------+
| ``result``         | ``value``                 | Value returned by sub-command, a |
|                    |                           | string or a boolean              |
+--------------------+---------------------------+----------------------------------+
| ``status``         | ``value``                 | Whether sub-command succeeded, a |
|                    |                           | boolean                          |
+--------------------+---------------------------+----------------------------------+

All values are strings, except ``args`` and ``shells`` which are arrays of
strings and the boolean values mentioned above.

Shell aliases and functions are described whatever the shells they are made for.
When a modulefile provides a definition for different shells under the same name,
there is one object per definition. The last one that applies to a given shell
is the one to retain.

::

    $ modulecmd json load foo/1.0
    {"op": "setenv", "name": "FOO", "value": "bar"}
    {"op": "setenv", "name": "LOADEDMODULES", "value": "foo/1.0"}
    {"op": "set-alias", "name": "foo", "value": "foo.sh --verbose"}
    {"op": "status", "value": true}

The last object is either a ``result`` or a ``status``. Nothing is output if
sub-command succeeds with neither a change to apply nor a value to return.
Changes described prior to a ``false`` status have to be applied: they were made
before the error occurred.

Messages are written to standard error. The exit status is the same as for the
other shells.

.. only:: html or latex

    .. versionadded:: 5.8

EXIT STATUS
-----------

:command:`modulecmd` exits with ``0`` on successful execution. Otherwise ``1``
is returned.

ENVIRONMENT
-----------

See the :ref:`ENVIRONMENT<module ENVIRONMENT>` section in the :ref:`module(1)`
man page.

FILES
-----

See the :ref:`FILES<module FILES>` section in the :ref:`module(1)` man page.

SEE ALSO
--------

:ref:`envml(1)`, :ref:`ml(1)`, :ref:`module(1)`, :ref:`modulefile(5)`
