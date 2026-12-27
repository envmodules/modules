.. _envml(1):

envml
=====

SYNOPSIS
--------

**envml** [*OPTION*]... [*MODULE_ACTION*]... [--] *COMMAND* [*ARG*]...

DESCRIPTION
-----------

The :command:`envml` command configures the environment using specified
Environment Modules actions and then given command.

This is useful for running a command in a modified environment without
permanently altering the current shell session.

:command:`envml` interprets its first arguments as module actions, then
switches to command execution after either encountering ``--`` or determining
that the remaining arguments form the actual command to run.

MODULE_ACTION FORMAT
--------------------

Each module action argument can be one of the following forms:

- ``purge``
  Unload all currently loaded modulefiles.

- ``restore[=coll]``
  Restore the module environment from the named collection ``coll``. If no
  name is given, restores the default collection.

- ``unload=mod1[&mod2...]``
  Unload one or more specified modulefiles.

- ``switch=mod1&mod2``
  Unload ``mod1`` and load ``mod2``.

- ``[load=]mod1[&mod2...]``
  Load one or more specified modulefiles. ``load=`` can be omitted.

Multiple MODULE_ACTIONs can be passed in a single argument using the colon
(``:``) separator. The ampersand (``&``) is used to specify multiple modules
in a single action.

COMMAND EXECUTION
-----------------

Everything following the ``--`` separator is treated as the command to execute
in the modified environment.

If no ``--`` separator is provided, :command:`envml` assumes the first
argument is a MODULE_ACTION and the remaining arguments form the command to
execute.

OPTIONS
-------

Options are only recognized before the first module action. Same options set
after it belong to the command to execute.

Verbosity options are those of the :command:`module` command. They apply to
every module action performed and have no effect on the executed command.

.. program:: envml

.. option:: --debug, -D, -DD

 Print debugging messages about the progress of module actions. Multiple
 :option:`-D` options increase the debug verbosity. The maximum is 2.

 .. only:: html or latex

    .. versionadded:: 5.8

.. option:: --help, -h

 Display usage information and exit.

.. option:: --silent, -s

 Turn off error, warning and informational messages of module actions.

 .. only:: html or latex

    .. versionadded:: 5.8

.. option:: --trace, -T

 Report details on module searches, resolutions, selections and evaluations
 in addition to printing verbose messages.

 .. only:: html or latex

    .. versionadded:: 5.8

.. option:: --verbose, -v, -vv

 Enable verbose messages during module actions. Multiple :option:`-v` options
 increase the verbosity level. The maximum is 2.

 .. only:: html or latex

    .. versionadded:: 5.8

EXAMPLES
--------

Restore default module collection then run ``command arg1 arg2``:

.. code-block:: sh

    envml restore command arg1 arg2

Purge all modules, then load ``mod1`` and ``mod2``, and run the command:

.. code-block:: sh

    envml purge:mod1:mod2 command arg1 arg2

Use the ``--`` separator to avoid ambiguity:

.. code-block:: sh

    envml restore load=mod1&mod2 -- command arg1 arg2

Report what is done to load ``mod1`` prior to running the command:

.. code-block:: sh

    envml -v mod1 command arg1 arg2

EXIT STATUS
-----------

The :command:`envml` command returns the exit status of the executed command
or ``1`` if a module action fails. In this latter case, the remaining module
actions are not performed and the command is not executed.

.. only:: html or latex

   .. versionchanged:: 5.8
      Command is not executed if a module action fails

DIAGNOSTICS
-----------

If the :command:`module` command is not available in the shell (i.e., not a
shell function), :command:`envml` will print an error and exit.

SEE ALSO
--------

:ref:`module(1)`, :ref:`modulecmd(1)`, :ref:`ml(1)`, :ref:`modulefile(5)`
