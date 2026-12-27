.. _exec-cmd-sub-command:

exec-cmd sub-command
====================

It is sometimes not easy to find out which module provides a given command.
Module names do not always tell the commands a software ships with, and
reading the content of every modulefile is not an option on sites providing
hundreds of them.

Linux distributions solve a similar problem with *command-not-found* tools:
when an unknown command is typed, the shell suggests the package to install
to get it. The *Mii* tool brings this facility to module users of the bash
and zsh shells. It is an external tool working around an existing module
installation: it maintains its own index of the commands found in the
directories that modulefiles add to :envvar:`PATH`, built from its own
analysis of the text of these modulefiles.

Objective is to provide the same kind of facility from the :command:`module`
command itself. It relies this way on the regular modulefile evaluation and
module search mechanisms: conditional code in modulefiles, hidden or forbidden
modules, shell aliases and functions, modulepaths enabled by other modules and
module cache are handled like for the other sub-commands. Following elements
are introduced:

* a ``cmd`` extra specifier, to query the modules that provide a given
  command
* an ``exec-cmd`` sub-command, that finds the module providing a command,
  loads it then runs the command
* a configuration option to call ``exec-cmd`` from the *command not found*
  hook of the shell
* another configuration option to record in cache files what modulefiles
  define, like the commands they provide, to speed up the search

Sub-command properties
----------------------

``exec-cmd`` sub-command expects the name of the command to run, followed by
the arguments to pass to this command::

    module exec-cmd cmd [arg...]

General properties:

* Shortcut name: none
* Accepted option: none
* Expected number of argument: 1 to N
* Accept boolean variant specification: no
* Parse module version specification: no
* Fully read modulefile when checking validity: no
* Sub-command only called from top level: yes
* Lead to modulefile evaluation: yes (``scan`` then ``load``)

``exec-cmd`` is implemented as a three-step process:

* search the modules providing *cmd* among all available modules (see
  `Search of providing modules`_)
* select one module among the search result (see `Result selection`_)
* load the selected module then run *cmd* with the specified arguments (see
  `Load and execution`_)

Command name and arguments
^^^^^^^^^^^^^^^^^^^^^^^^^^

*cmd* is a bare command name. A *cmd* specified as a path name (absolute or
relative: it contains a directory separator character) is not supported and
leads to an error. A command designated by its path name is not searched by
the shell in :envvar:`PATH`, thus no module can be said to provide it. A
*cmd* starting with ``~`` is treated the same way: shells expand a leading
``~`` into the path of a home directory, and so do the file commands of Tcl
prior to version 9.

An error is also obtained if *cmd* is an empty string or if it starts with
``-``. A command-line switch set after ``exec-cmd`` is this way not searched
as a command.

*cmd* cannot contain a comma or a colon character: an error is returned.
These characters are separators in the extra specifier *cmd* is searched with
(see `Search of providing modules`_). A comma delimits the alternative
values of a specifier, thus ``foo,bar`` would be searched as command ``foo``
or command ``bar``.

Everything following ``exec-cmd`` on the command line is *cmd* and its
arguments. These arguments are passed as is to the command and are not
interpreted by :command:`module`, even if they correspond to one of its
command-line switches. As a consequence, the command-line switches intended
to :command:`module` have to be set before ``exec-cmd`` on the command line.
Among them, the switches specific to other sub-commands (like
:option:`--terse`) are ignored.

Command-line parsing stops as soon as ``exec-cmd`` is found, whether it is
called directly, through the :command:`ml` command or through a sub-command
alias.

Search of providing modules
^^^^^^^^^^^^^^^^^^^^^^^^^^^

``exec-cmd`` triggers an :ref:`extra-match-search` over all available
modules, like done by :subcmd:`spider` sub-command: enabled modulepaths and
modulepaths enabled by the modules found are searched. Query corresponds to
the new ``cmd`` extra specifier (see `cmd extra specifier`_) set to the
command name. The search performed is equivalent to::

    module spider --default --indepth cmd:<cmd>

The modules returned are those that can be reported by :subcmd:`spider`.
Hidden modules are not part of the result, nor are the forbidden modules that
are not evaluated in ``scan`` mode. Errors raised by the modulefiles and the
modulepath rc files evaluated during the search are not reported, like on a
search made with :subcmd:`avail` or :subcmd:`spider`.

Modulefiles are the elements to find: search is made in depth whatever the
value of the :mconfig:`spider_indepth` configuration option. The search query
is the ``cmd:<cmd>`` module specification, parsed like the queries passed to
the other sub-commands. Advanced version specifiers are enabled the time to
parse it: ``exec-cmd`` does not require :mconfig:`advanced_version_spec` to
be enabled. The other characters that are special in a module specification
(like ``@`` or ``+``) are accepted in *cmd*, as the value of an extra
specifier is not split on them.

:subcmd:`spider` first scans modulefiles to collect the modulepaths they
enable, then performs its search on all the modulepaths found, which scans
modulefiles again if the search query requires it. ``exec-cmd`` walks through
the modulepaths once: the scan triggered by its search query on a modulepath
gives both the modules providing *cmd* and the modulepaths to search next. A
modulefile is evaluated once in ``scan`` mode.

During the search, the name of the running sub-command is ``spider`` for the
code that depends on it (extra match search trigger, case sensitivity of the
search, tags collected for the result). :mfcmd:`module-info
command<module-info>` returns this name during the ``scan`` evaluation of
modulefiles.

``exec-cmd`` does not distinguish loaded modules from those that are not
loaded. A loaded module that provides *cmd* is part of the result.

``exec-cmd`` only looks at what modules provide. It does not check if *cmd*
is already available in current environment. An error is returned if no
module provides *cmd*, even if this command can be found in the directories
currently set in :envvar:`PATH`.

FUTURE: an option may be added to restrict the search to the enabled
modulepaths, like done by :subcmd:`avail`, rather searching all the
modulepaths like :subcmd:`spider`.

Result selection
^^^^^^^^^^^^^^^^

When several modules sharing the same module name in the same modulepath
provide *cmd*, only one of them is retained: the default version of this
module, whether it is explicitly defined or implicit. This is the behavior of
the :option:`--default` filter of :subcmd:`avail` and :subcmd:`spider` when
combined with an extra specifier:

* the default version is determined among the versions that provide *cmd*
* if an explicitly defined default version does not provide *cmd*, the
  implicit default (highest version) among those providing it is retained

For instance if ``foo/1.0`` and ``foo/1.5`` provide the ``bar`` command and
``foo/2.0`` does not, ``foo/1.5`` is retained even if ``foo/2.0`` is the
default version of ``foo``. ``foo/1.0`` is retained if it is set as the
default version.

The highest version is retained even if :mconfig:`implicit_default` is
disabled. This option tells if a module can be designated without its
version. Here module to load is not designated by user and one version has to
be retained among those providing *cmd*.

This filter has limits:

* An explicitly defined default version that is hidden or that does not
  exist remains the default version of its module even if it cannot be part
  of the result. No version of this module is retained then, even if other
  versions provide *cmd*.
* A modulefile that has no version (it is not stored in a module directory)
  may not be retained if a symbolic version is attached to it. It depends on
  the order the elements of its modulepath are processed, thus on their
  names.

When no other module provides *cmd* in these situations, ``exec-cmd`` returns
an error whereas a search made without the :option:`--default` filter reports
the modules that are not retained.

Modules of the same name stored in different modulepaths are distinct
results.

Then, depending on the number of modules retained:

* no module: an error is returned
* one module: it is loaded and *cmd* is run right away
* several modules: user has to choose, see `Multiple providing modules`_

Load and execution
^^^^^^^^^^^^^^^^^^

Selected module is loaded like done by :subcmd:`load` sub-command, then *cmd*
is run with its arguments. If the selected module is already loaded, *cmd* is
directly run.

The load is made in verbose mode: a *Loading* message is reported for each
module loaded even if :mconfig:`verbosity` is set to ``normal``, like done
when a collection is restored. User has to know what is loaded in its
environment, as the module to load was not designated by its name.
``exec-cmd`` is added to the sub-commands, like :subcmd:`restore`, for which
the header of each module evaluation is reported in ``normal`` verbosity
mode.

::

    $ module exec-cmd samtools --version
    Loading samtools/1.21
    samtools 1.21

*cmd* is not run if the module load fails. Error is reported and
:command:`module` returns an error exit code. No module is left loaded in
this case: if a *via* module has been loaded prior the failure, its load is
rolled back.

*cmd* is not run either if an error is reported during a load that yet
succeeds, when modulefile catches the error raised by one of its commands for
instance. Module stays loaded like with the :subcmd:`load` sub-command and
:command:`module` returns an error exit code.

During the load evaluation, :mfcmd:`module-info command<module-info>` returns
``exec-cmd``.

Via modules
"""""""""""

Selected module may be stored in a modulepath that is not currently enabled.
One or more *via* modules have to be loaded to enable this modulepath (see
:ref:`spider-sub-command`). In this case the load performed contains all
these *via* modules, in the order they have to be loaded, followed by the
selected module. If ``baz/3.0`` is available via ``bar/2.0``, which is itself
available via ``foo/1.0``, the load performed is equivalent to::

    module load foo/1.0 bar/2.0 baz/3.0

*Via* modules are those collected during the spider search. When several
modules enable the same modulepath, the first one evaluated is retained.

A *via* module that is already loaded is not loaded again. If the modulepath
it enables has been disabled since, selected module cannot be located and an
error is returned.

Running the command
"""""""""""""""""""

*cmd* is run in the shell session where the module has just been loaded. It
is run by its name, not by the path name of the file found during the
search. Result is the same as if user had loaded the module then typed the
command:

* *cmd* inherits the standard input, output and error channels of the
  :command:`module` command call.
* Messages of :command:`module` (load report, choice menu, errors) are sent
  like for the other sub-commands: to *stderr*, or to *stdout* when output
  redirection is enabled (see :mconfig:`redirect_output`).
* Exit code of :command:`module` is the exit code of *cmd*.
* An alias or a function defined by the module just loaded is found.

*cmd* is run neither by :file:`modulecmd.tcl` nor from the shell code it
generates: the :command:`module` shell function evaluates this code under
redirections, pipes or output captures that must not apply to *cmd*.
Generated code only records the command line in a shell variable named
``_mlexec``. Shell function runs it once code evaluation is over:

1. Shell function clears ``_mlexec`` prior calling :file:`modulecmd.tcl`. A
   value inherited from the environment or left by a previous call is never
   run. On *csh* and *tcsh*, where an environment variable is seen like a
   shell variable, both kinds of variable are unset.
2. :file:`modulecmd.tcl` defines ``_mlexec`` in the generated code if a
   module is selected and is loaded without any error reported.
3. Shell function evaluates the generated code, then restores what it has
   changed in the shell for this evaluation (like ``IFS`` on *sh* shells or
   ``prompt`` on *csh* shells).
4. If ``_mlexec`` is defined, shell function runs the command line it holds
   and returns its exit code. Otherwise it returns the result of the code
   evaluation, like it does for the other sub-commands.

Scope of ``_mlexec`` and the way exit code of *cmd* is returned depend on the
shell:

* On *sh* kind of shells, ``_mlexec`` is a variable local to the shell
  function and is not erased. *cmd* is the last command of this function,
  which returns this way its exit code. *cmd* sees ``_mlexec`` if it is a
  shell alias or function. On *ksh93*, ``typeset`` does not make a variable
  local to a function defined with the ``name()`` syntax: ``_mlexec`` stays
  defined in the shell session, like the other variable this function
  declares.
* On *csh* and *tcsh*, ``_mlexec`` is erased before *cmd* is run: *cmd* has to
  be the last command of the :command:`module` alias for its exit code to be
  returned. ``_mlexec`` does not remain in the shell session and it is not
  seen by *cmd*.
* On *fish*, ``_mlexec`` is a global variable, as a function cannot set a
  variable local to the function that calls it. It is erased once *cmd* has
  run, then exit code of *cmd* is returned. *cmd* sees ``_mlexec`` if it is a
  shell function.
* On *pwsh*, a common function evaluates the generated code on behalf of the
  functions run by user. ``_mlexec`` is a variable local to this common
  function, which returns the command line with its other results for its
  caller to run it as its last command. No variable has to be erased from the
  shell session this way.
* On *rc*, ``_mlexec`` is local to the :command:`module` function. As every
  variable is exported on this shell, it is erased before *cmd* is run. *cmd*
  is the last command of the function, which returns this way its exit code.

Record and execution of the command line depend on the shell:

+------------+--------------------------------------+-----------------------+
| Shell      | Record in generated code             | Command line run with |
+============+======================================+=======================+
| sh, bash,  | ``_mlexec='cmd arg...';``            | ``eval``              |
| ksh, zsh   |                                      |                       |
+------------+--------------------------------------+-----------------------+
| csh, tcsh  | ``set _mlexec = 'cmd arg...';``      | ``eval``              |
+------------+--------------------------------------+-----------------------+
| fish       | ``set -g _mlexec cmd arg...;``       | List run as command   |
+------------+--------------------------------------+-----------------------+
| pwsh       | ``$_mlexec = '& cmd arg...'``        | ``Invoke-Expression`` |
+------------+--------------------------------------+-----------------------+
| rc         | ``_mlexec=('cmd' 'arg'...)``         | List run as command   |
+------------+--------------------------------------+-----------------------+

For instance, ``module exec-cmd samtools view 'my file'`` generates the
following record on *bash*::

    _mlexec='samtools '\''view'\'' '\''my file'\''';

Each argument is quoted to be passed verbatim to *cmd*. Where the command
line is recorded as a string, special characters are escaped for its two
evaluations (variable definition, then execution), including the history
substitution character on *csh* and *tcsh*. *cmd* is not quoted: its name is
expected not to contain any character special to the shell and, on *sh* and
*csh* kinds of shell, a quoted word is not expanded as an alias. Command line
is parsed when it is run: an alias defined by the generated code is known at
this time.

Output redirection is honored like for the other sub-commands. It applies to
the evaluation of the generated code, thus to the messages of
:command:`module`. It does not apply to *cmd*, which is run once this
evaluation is over: error channel of *cmd* is not merged in its output
channel. When output redirection is enabled, messages of :command:`module`
are sent to *stdout* like the output of *cmd*. They are kept apart on
*stderr* if :option:`--no-redirect` is set.

Limits:

* Shell function looks for the :option:`--redirect` and
  :option:`--no-redirect` switches among all its arguments. Such switch set
  among the arguments of *cmd* also changes where the messages of
  :command:`module` are sent.
* ``exec-cmd`` requires the :command:`module` shell function. Evaluating the
  code generated by :file:`modulecmd.tcl` is not enough to run *cmd*. A
  shell session whose function has been defined by a Modules version that
  does not handle ``_mlexec`` loads the module without running *cmd*.
* On *bash*, aliases are not expanded in a non-interactive shell. A command
  provided as an alias cannot be run there.
* On *csh* and *tcsh*, :command:`module` is an alias made of several
  commands, whose arguments are passed to the :file:`modulecmd.tcl` call.
  Like for the other sub-commands, a redirection set on the command line
  applies to this call and not to *cmd*. An output redirection even diverts
  the generated code, which is not evaluated. *cmd* gets the channels of the
  shell session. Only a pipe set after the :command:`module` command applies
  to *cmd*, as it is the last command of the alias. A redirection or a pipe
  set on a subshell running the alias, like ``(module exec-cmd cmd) <file``,
  applies to all the commands of this alias, thus to *cmd*. Module is then
  loaded in this subshell only.
* On *csh* and *tcsh*, arguments are passed to :file:`modulecmd.tcl` by the
  :command:`module` alias, like for the other sub-commands. A newline
  character they hold is turned into a space and a history substitution
  character may have to be escaped twice. When the :mconfig:`wa_277`
  workaround is enabled, alias quotes neither these arguments nor the
  generated code it evaluates: a command line holding characters special to
  the shell is not passed verbatim to *cmd*.
* On *pwsh*, messages of :file:`modulecmd.tcl` are collected by the shell
  function and reported prior running *cmd*. Choice menu cannot be offered:
  session is considered not interactive.
* On *pwsh*, shell function does not take pipeline input: PowerShell reports
  an error for the objects piped to this function and *cmd* does not get
  them. *cmd* reads the standard input of the PowerShell process.
* On *pwsh* on Unix systems, PowerShell expands the arguments a function
  passes to an external command, even if they were quoted on the command
  line of this function: a wildcard pattern is replaced by the files it
  matches and a leading tilde character by the home directory. Shell
  function passes its arguments this way to :file:`modulecmd.tcl`, whatever
  the sub-command. An argument of *cmd* is thus not passed verbatim in such
  case.

``exec-cmd`` is available on *sh*, *bash*, *ksh*, *zsh*, *csh*, *tcsh*,
*fish*, *pwsh* and *rc* shells. An error is returned on the other kinds of
shell supported by :file:`modulecmd.tcl`: *cmd*, *nu*, *xonsh* and *elvish*
shells and scripting languages. An error is also returned on Windows platform,
whatever the shell (see `Windows platform`_).

Multiple providing modules
^^^^^^^^^^^^^^^^^^^^^^^^^^

When several modules are retained, all of them are reported one per line,
each prefixed by an index number.

* If *via* modules are needed to reach a module, they are reported next to
  the module name the same way it is done on modulepath header: ``(via
  foo/1.0 > bar/2.0)``.
* If tags apply to a module, they are reported like on :subcmd:`avail`
  output. Loaded modules are this way identified through the ``loaded`` tag.
* Modules are reported in the order of the modulepaths they are stored in,
  as reported by :subcmd:`spider`, then sorted by name.

::

    $ module exec-cmd mpirun -n 4 ./a.out
    Several modules provide 'mpirun' command:
     1) mpich/4.2
     2) openmpi/4.1 <L>
     3) openmpi/5.0 (via gcc/14.2)
     4) openmpi/5.0 (via gcc/14.2 > cuda/12.4)

    Select module to load [1-4]:

If session is interactive, a menu is provided after this list for user to
select the index of the module to load. Once a valid index is entered, the
designated module is loaded and *cmd* is run, as described in `Load and
execution`_. An empty or an invalid answer cancels the execution: an error is
returned.

If session is not interactive, ``exec-cmd`` ends in error after reporting the
list, as the selection cannot be made automatically.

Session is considered interactive when both the standard input and the
message channel (*stderr*) of :file:`modulecmd.tcl` are attached to a
terminal (``is_stdin_tty`` and ``is_stderr_tty`` states). Pager is disabled
for this sub-command, as answer is expected right after the list. Testing
the standard input is essential: when *cmd* is fed by a pipe, this pipe is
the standard input of :file:`modulecmd.tcl`. Reading the answer from it
would consume the data intended to *cmd*.

When output redirection is enabled, the message channel of
:file:`modulecmd.tcl` is the standard output of the :command:`module`
command. Session is not interactive if this output is sent to a file or a
pipe: list of modules and error are written there.

cmd extra specifier
-------------------

A new ``cmd`` extra specifier is added to the :ref:`extra-match-search`
mechanism. It returns the modulefiles that provide the specified command::

    module avail cmd:mpirun
    module spider cmd:mpirun

It follows the properties of the other extra specifiers: it is accepted on
*return all matching modules* context, several values act as an *OR*
operation (``cmd:gcc,gfortran``), several specifiers act as an *AND*
operation, and ``not:`` prefix is supported. Value is a full command name: no
wildcard character is taken into account. Like for ``exec-cmd``, a value
specified as a path name or starting with ``~`` is an error.

An error is returned when this extra specifier is set in a search query on
Windows platform, where it is not supported (see `Windows platform`_).

A modulefile provides a command if, once evaluated in ``scan`` mode:

* one of the directories it adds to :envvar:`PATH` contains a file named
  after the command that current user can execute
* or it defines a shell alias named after the command
* or it defines a shell function named after the command

+--------------------+-----------------------------------------+
| Modulefile command | Extra specifier                         |
+====================+=========================================+
| append-path        | cmd (if envvar is PATH)                 |
+--------------------+-----------------------------------------+
| prepend-path       | cmd (if envvar is PATH)                 |
+--------------------+-----------------------------------------+
| set-alias          | cmd                                     |
+--------------------+-----------------------------------------+
| set-function       | cmd                                     |
+--------------------+-----------------------------------------+

Directories added to PATH
^^^^^^^^^^^^^^^^^^^^^^^^^

Directories taken into account are those added to :envvar:`PATH` with the
:mfcmd:`append-path` and :mfcmd:`prepend-path` modulefile commands. A single
call to one of these commands may add several directories: several values
are accepted and each value may hold several directories separated by the
delimiter character. All directories obtained once command arguments are
parsed are retained.

Directories designated by a relative path name and empty directory names are
ignored: what they point to depends on the current working directory.

Changes made to :envvar:`PATH` with :mfcmd:`setenv` or :mfcmd:`pushenv` are
not taken into account. These commands replace the whole value of the
variable. The value they set often embeds the current value of
:envvar:`PATH` (``setenv PATH /path/to/bin:$env(PATH)``): directories added
by the modulefile cannot be reliably told apart from those already set.

:mfcmd:`source-sh` is covered when the script adds directories at the
beginning or at the end of :envvar:`PATH`: such change is translated into
:mfcmd:`prepend-path` and :mfcmd:`append-path` commands, which are evaluated
in ``scan`` mode. Another kind of change of this variable is translated into
a :mfcmd:`setenv` command, which is ignored.

:mfcmd:`remove-path` and :mfcmd:`unsetenv` do not provide any command and are
ignored.

Changes made to ``env(PATH)`` with the ``set`` Tcl command are not taken into
account. Such change only affects the environment of the modulefile
evaluation: it is not transmitted to the shell session when modulefile is
loaded. A directory added this way to :envvar:`PATH` is not seen by user once
module is loaded, thus module does not provide the commands this directory
contains.

Directory analysis
^^^^^^^^^^^^^^^^^^

Analysis of a directory tells if a command is part of it and if it can be
executed by current user. A directory entry is a command if:

* it is a file, or a symbolic link resolving to a file
* current user is granted the right to execute it

Directory content is not searched recursively. Match is exact. Entry is tested
by its name, so letter case is told apart unless the file system holding the
directory ignores it.

When searching for a command name, there is no need to list the whole content
of each directory. Test is limited to the entry named after the searched
command in each directory collected. Full directory content is only listed
when commands are recorded in cache (see `Static elements in module
cache`_).

Result obtained for a directory is kept in memory during the
:file:`modulecmd.tcl` run, as a directory is often shared by several
modulefiles (the different versions or variants of a software for instance).

Shell aliases and functions
^^^^^^^^^^^^^^^^^^^^^^^^^^^

Aliases and functions defined with :mfcmd:`set-alias` and
:mfcmd:`set-function` are already collected during ``scan`` evaluation. Their
name is also recorded for the ``cmd`` extra specifier.

They are only retained if current shell supports them (see the *Shell
support* section of :manpage:`modulefile(5)`). A function is for instance not
a provided command on *csh* shell, where :mfcmd:`set-function` has no effect.

These names may also be obtained from module cache, where they are recorded
with the shells they apply to (see `Aliases and functions per shell`_).

Recording and filtering
^^^^^^^^^^^^^^^^^^^^^^^

Unlike other extra specifiers, ``cmd`` is not fully resolved by ``scan``
evaluation. Directories added to :envvar:`PATH` by each modulefile are
recorded in ``g_scanModuleElt`` structure during this evaluation (``cmd-dir``
key), along with alias and function names (``shell-cmd`` key). Directory
analysis is performed at the filtering step and only if ``cmd`` extra
specifier is part of the query. Search queries that do not use this specifier
are not slowed down.

Scan evaluation
^^^^^^^^^^^^^^^

Accuracy of the ``cmd`` extra specifier depends on the ability of the
``scan`` evaluation to return the directories a modulefile adds to
:envvar:`PATH` when it is loaded. The ``scan`` evaluation mode evolves on two
aspects to get this accuracy: environment variables and variants are defined
during the evaluation. This evolution applies to every ``scan`` evaluation,
whatever the query that triggers it. A modulefile is still evaluated the same
way whatever the query, and all extra specifiers benefit from it.

**Environment variables**: up to now, a variable defined by a modulefile
command was set to an empty value during a ``scan`` evaluation, unless
already defined. A modulefile referring to a variable it has just defined got
a wrong result::

    setenv FOO_ROOT /path/to/foo
    prepend-path PATH $env(FOO_ROOT)/bin

Directory obtained in ``scan`` mode with above example was :file:`/bin`
instead of :file:`/path/to/foo/bin`. Environment variables are now defined
during a ``scan`` evaluation:

* :mfcmd:`setenv` and :mfcmd:`pushenv` set variable to the specified value
* :mfcmd:`append-path`, :mfcmd:`prepend-path` and :mfcmd:`remove-path` add
  elements to or remove elements from the value of variable, with the rules
  applied when modulefile is loaded. Reference counters and priorities of
  the elements are not managed: each element counts once.
* :mfcmd:`unsetenv` clears variable, like done when modulefile is loaded

What a modulefile observes of a variable it has changed is this way the same
on ``scan`` and ``load`` evaluations, apart from the effect of reference
counters and priorities (see :ref:`extra-match-search`).

Environment is restored at the end of each modulefile evaluation. A
modulefile must not see the variables defined by the modulefiles evaluated
before it. Up to now, a variable initialized to an empty value stayed defined
for the evaluations that followed.

**Variants**: a modulefile is evaluated once in ``scan`` mode, whatever the
number of variants it defines and the number of values they accept. It is
expected that this single evaluation fetches directories, aliases and
functions that are representative of what the module provides. Up to now,
variants were set to an empty value during this evaluation. If the directory
added to :envvar:`PATH` depended on a variant value, directory collected did
not exist. Variants are now set to their default value during a ``scan``
evaluation. A variant that does not have a default value is still set to an
empty value.

**Performance**: cost of this evolution has been measured on a modulepath
whose modulefiles resemble those generated by software build frameworks
(eight :mfcmd:`prepend-path` and three or four :mfcmd:`setenv` each), with 90
variables defined in environment.

* Setting variants to their default value has no measurable cost.
* Defining then restoring environment variables adds about 0.15 ms (Tcl 8.6)
  to 0.2 ms (Tcl 9.0) to the ``scan`` evaluation of each modulefile, which is
  13 to 16 microseconds per modulefile command changing a variable. On a
  modulepath of 500 modulefiles, a search that evaluates all of them goes
  from 0.14 to 0.22 second (Tcl 8.6) and from 0.16 to 0.26 second (Tcl 9.0).
* Searches that do not trigger a ``scan`` evaluation and ``whatis``
  evaluations are not affected.

This cost comes from the ``env`` Tcl array. Reading, writing or testing the
existence of one of its elements takes 8 (Tcl 8.6) to 18 microseconds (Tcl
9.0) with an environment of this size, far more than for a regular variable.
Implementation has to limit the number of accesses to this array:

* Previous value of a variable is obtained from a copy of the environment
  kept in a regular Tcl variable. Two accesses to ``env`` are this way needed
  per variable changed: one to set it, one to restore it.
* Environment is restored by reverting the variables changed. Saving the
  whole ``env`` array before each evaluation costs five to six times more.
* The procedures that update environment on ``load`` evaluation mode are
  not called. With the accesses to ``env`` they make and the reference
  counter and priority variables they maintain, a search that evaluates all
  modulefiles takes about twice as long. Only the computation of the new
  value of a path-like variable is shared with them.
* A variable unset when environment is restored also has to be unset in the
  modulefile interpreter, which is reused from one evaluation to the next.
  Its ``env`` array keeps the element otherwise, and reading it raises an
  error.

**Other limits**: modulefiles that do not cope with the ``scan`` evaluation
mode (code restricted to the ``load`` mode for instance) or that define
:envvar:`PATH` through shell code sent to *stdout* cannot be analyzed.

FUTURE: on *ksh*, when a command is not found in :envvar:`PATH`, a function
definition file named after this command is searched in the directories
listed in ``FPATH`` environment variable. Modulefiles adding directories to
this variable may be considered as providing commands on this shell.

Command not found
-----------------

Several shells call a specific function when a command typed cannot be found.
A new configuration option, ``command_not_found``, makes this function call
``module exec-cmd``. User typing a command provided by a module that is not
loaded gets this module loaded and the command run, or the list of modules to
choose from.

* ``command_not_found`` configuration option

  - Boolean value, disabled by default
  - Can be changed at installation time with
    ``--enable-command-not-found`` option
  - Superseded by the ``MODULES_COMMAND_NOT_FOUND`` environment variable

Option is disabled by default not to disturb users: when enabled, every
mistyped command triggers a search among all available modules.

When option is enabled, the function is generated for current shell by
:subcmd:`autoinit` sub-command, along with the definition of the
:command:`module` shell function. As a result, option has to be set in the
:file:`initrc` configuration file or in the environment before Modules
initializes. Changing it afterward has no effect on current shell session.

Function is only generated when the shell session is interactive: its error
channel is attached to a terminal. It is the test already applied by
:subcmd:`autoinit` to source the shell completion script. Batch jobs and
other sessions without a terminal are this way preserved from an unexpected
module search and load when they call an unknown command. A script that
initializes Modules while it is run from a terminal passes this test:
function is defined in the shell running this script.

Function is defined for *bash*, *zsh* and *fish* shells:

+-------+--------------------------------+-----------------+
| Shell | Function                       | Minimal version |
+=======+================================+=================+
| bash  | ``command_not_found_handle``   | 4.0             |
+-------+--------------------------------+-----------------+
| zsh   | ``command_not_found_handler``  | 4.3.5           |
+-------+--------------------------------+-----------------+
| fish  | ``fish_command_not_found``     | 3.2             |
+-------+--------------------------------+-----------------+

Older versions of these shells do not call such function when a command is
not found. As :subcmd:`autoinit` does not know the version of the shell it
generates code for, function is also defined on these versions: it is never
called there and shell reports its regular *command not found* error. On
*zsh*, version 5.3 is required to get the exit code of the function returned
(see `Hook behavior`_).

Option has no effect on the other shells, including *pwsh*: no function is
generated for them (see `Other shells`_).

Generated function:

* passes the command name and arguments it receives to ``module exec-cmd``
* disables output redirection on this call with the :option:`--no-redirect`
  switch. Output of the function is the output of the command typed, which
  user may send to a file, send to a pipe or capture. Messages of
  :command:`module` (load report, list of modules, errors) are kept apart on
  *stderr*, even if :mconfig:`redirect_output` is enabled. Choice menu is
  this way offered when the output of the command is redirected. As
  :option:`--no-redirect` takes precedence in the :command:`module` shell
  function, a :option:`--redirect` switch found among the arguments of the
  command typed does not change where messages are sent.
* returns the exit code obtained. When no module provides the command, the
  error reported by ``exec-cmd`` takes the place of the *command not found*
  message of the shell and exit code is ``1`` instead of ``127``.
* protects against recursion: if command is still not found after the module
  load, shell calls the function again from itself. A guard variable named
  ``_mlcnf`` is set prior calling ``module exec-cmd``. When function finds
  this variable set, it reports a *command not found* message and returns
  ``127``. On *bash* and *zsh*, function runs in a subshell: variable does
  not have to be cleared. On *fish*, function runs in current shell and the
  nested call is another function scope: variable is global and is erased
  once ``module exec-cmd`` returns.

For instance on *bash*::

    command_not_found_handle() {
       if [ -n "${_mlcnf:-}" ]; then
          echo "$1: command not found" >&2;
          return 127;
       fi;
       _mlcnf=1;
       module --no-redirect exec-cmd "$@";
    };

A function of the same name defined earlier (by a *command-not-found* tool of
the Linux distribution for instance) is replaced. It is not preserved to be
called when no module provides the command.

Hook behavior
^^^^^^^^^^^^^

Behavior of the hook provided by each supported shell (bash 5.3, zsh 5.9,
fish 4.6) determines what can be achieved.

+-------------------------------------+------+------+------+
| Property                            | bash | zsh  | fish |
+=====================================+======+======+======+
| Function runs in current shell      | no   | no   | yes  |
+-------------------------------------+------+------+------+
| Exit code of function is returned   | yes  | yes  | no   |
+-------------------------------------+------+------+------+
| Redirections and pipes apply        | yes  | yes  | no   |
+-------------------------------------+------+------+------+
| Function can read from terminal     | yes  | yes  | yes  |
+-------------------------------------+------+------+------+
| Called for a command with path name | no   | no   | yes  |
+-------------------------------------+------+------+------+
| Called in non-interactive shell     | yes  | yes  | yes  |
+-------------------------------------+------+------+------+

On *zsh*, exit code of the function is returned starting version 5.3. On
older versions a non-zero exit code makes zsh report its regular *command not
found* error and return ``127``.

Consequences on the *command not found* feature:

* On *bash* and *zsh*, function is run in a subshell. Module is loaded in
  this subshell: it is not loaded anymore once command has ended. Search and
  load are performed again the next time the command is typed. The *Loading*
  message reported tells user which module to load to get the command
  persistently.
* On *fish*, function is run in current shell. Module loaded stays loaded:
  next call to the command does not go through the function. On the other
  hand, the command typed is always reported as failed (exit code ``127``),
  whatever the function returns. Redirections and pipes set on the command
  line do not apply to the function, and the other commands of a pipeline
  are not run. Output of a command run this way is sent to the error channel
  of the shell. Despite these limits, function runs the command on *fish*
  like on the other shells, rather than only reporting the modules that
  provide it.
* On *fish*, function is also called when the command is specified with a
  path name. ``exec-cmd`` returns an error in this case.
* When the command is fed by a pipe, function inherits this pipe as standard
  input. Session is this way not considered interactive by ``exec-cmd``. A
  redirection or a pipe set on the output of the command does not have this
  effect, as messages of :command:`module` are sent to *stderr*.
* Function is called in non-interactive shells too. A script calling an
  unknown command would trigger a module search if function was defined in
  the shell that runs it. This is why function is only generated for
  interactive sessions. For the same reason it is not exported on *bash*,
  unlike the :command:`module` function: a script started from an
  interactive session does not inherit it. This script gets the function if
  it initializes Modules itself, for instance through the shell startup file
  when :mconfig:`set_shell_startup` is enabled.

Other shells
^^^^^^^^^^^^

``command_not_found`` option has no effect on the shells other than *bash*,
*zsh* and *fish*.

No equivalent mechanism exists on *sh*, *ksh*, *csh*, *tcsh* and *cmd*
shells. Defining a function or an alias named like the bash or zsh hook has no
effect on dash, ksh93u+m and tcsh. Function is not generated for the ``sh``
shell name, even if *bash* supports its hook when run in POSIX mode.

*pwsh* is not supported, although PowerShell provides such a mechanism since
version 3.0 with the ``$ExecutionContext.InvokeCommand.CommandNotFoundAction``
script block. When several modules provide the command, the selection menu
cannot be offered on this shell (see `Running the command`_).

FUTURE: support may be added for *pwsh* once the selection menu is usable on
this shell. Following properties of the PowerShell hook have to be taken into
account:

* It runs in current session and provides a replacement script block that
  takes the place of the missing command in the pipeline. Module loaded stays
  loaded, exit code is returned and redirections and pipes apply.
* It is also called when the command is specified with a path name and in
  non-interactive sessions.
* It is first called with the command name prefixed by ``get-``, an attempt
  that has to be ignored.
* On Windows, where :subcmd:`autoinit` is not available for *pwsh*, it has to
  be defined by the :file:`init/pwsh.ps1` initialization script.
* The *feedback providers* introduced in PowerShell 7.4 are not an
  alternative: they give suggestions after the failure and cannot substitute
  a command.

Static elements in module cache
-------------------------------

Searching the modules providing a command requires to evaluate all available
modulefiles and to test the directories they add to :envvar:`PATH`. Module
cache saves the I/O operations needed to get the content of modulefiles (see
:ref:`module-cache`), but what modulefiles define is still obtained by
evaluating them each time it is needed.

A new configuration option, ``cache_static_elements``, makes
:subcmd:`cachebuild` also record in cache files some of the elements obtained
from the evaluation of each modulefile. These elements are *static*: they are
determined once, when cache is built, and read as is when cache is used.

* ``cache_static_elements`` configuration option

  - Colon-separated list of the additional elements to record in cache files
  - Empty by default
  - Can be changed at installation time with
    ``--with-cache-static-elements`` option
  - Superseded by the ``MODULES_CACHE_STATIC_ELEMENTS`` environment variable
  - As a list option, elements may be appended or subtracted with the ``+``
    and ``-`` prefixes of the :subcmd:`config` sub-command
  - An error is returned when an unknown element is set

Elements that can be recorded:

+---------------+-------------------------+----------------------------------+
| Element       | Recorded for each       | Cache commands                   |
|               | modulefile              |                                  |
+===============+=========================+==================================+
| ``cmd``       | Commands found in the   | ``modulefile-cmd``,              |
|               | directories it adds to  | ``limited-access-cmd``,          |
|               | PATH                    | ``limited-access-cmd-directory`` |
+---------------+-------------------------+----------------------------------+
| ``shell-cmd`` | Shell aliases and       | ``modulefile-shell-cmd``         |
|               | functions it defines    |                                  |
+---------------+-------------------------+----------------------------------+
| ``use``       | Modulepaths it enables  | ``modulefile-use``               |
+---------------+-------------------------+----------------------------------+

Option is empty by default not to disturb users generating cache files. As
soon as an element is set, :subcmd:`cachebuild` evaluates every modulefile in
``scan`` mode. With the ``cmd`` element, it also lists the content of the
directories they add to :envvar:`PATH`. This can take a lot longer than
recording file contents.

Option only affects :subcmd:`cachebuild`. When a cache file is used, the
static elements it contains are taken into account whatever the value of
this option.

The ``cmd`` and ``shell-cmd`` elements are not supported on Windows platform
(see `Windows platform`_): they are left out of the elements to record when
cache is built there.

FUTURE: other elements collected during a ``scan`` evaluation may be added to
this list.

Cache format
^^^^^^^^^^^^

New commands are added to the cache file format: one describes the cache
file, one records a virtual module and the others record the elements of a
module. The latter take a module name and version as first argument, like
``modulefile-content``.

* ``static-elements`` lists the static elements recorded in the cache file.
  It takes the list of these elements as argument and is set once, before any
  other record::

      static-elements {cmd shell-cmd use}

* ``virtual-module`` records a virtual module. It takes the name and version
  of this module. Static elements of this module are recorded (see `Virtual
  modules`_)::

      virtual-module foo/2.0

* ``modulefile-cmd`` records the commands found in the directories the module
  adds to :envvar:`PATH` that anyone can execute. Second argument is the list
  of command names::

      modulefile-cmd foo/1.0 {foo foo-config}

* ``limited-access-cmd`` records the commands found in these directories that
  only some users can execute. Following arguments are pairs, each made of
  the path name of a directory, then the list of the names of such commands
  found in this directory. When cache is used, a command of this list is
  retained only if current user is able to execute the file named after it
  in this directory::

      limited-access-cmd foo/1.0 /path/to/foo/bin {foo-admin foo-debug}

* ``limited-access-cmd-directory`` records the directories the module adds to
  :envvar:`PATH` that only some users can access. Second argument is the list
  of path names of these directories. Commands they contain are not recorded:
  they are searched when cache is used, by the users able to access these
  directories::

      limited-access-cmd-directory foo/1.0 {/path/to/foo/sbin}

* ``modulefile-shell-cmd`` records the commands the module provides through
  shell aliases and shell functions. Following arguments are pairs, each
  made of the list of the shells supporting a command, then the name of the
  alias or function that provides this command. When cache is used, a name is
  retained only if current shell is part of the shell list it is paired
  with. For instance, when cache is built from a *bash* shell::

      modulefile-shell-cmd foo/1.0 bash foo-setup bash foo

* ``modulefile-use`` records the modulepaths the module enables. Second
  argument is the list of these modulepaths::

      modulefile-use foo/1.0 {/path/to/foo/1.0/modulefiles}

``static-elements`` command tells what is known from a cache file. An element
it lists is recorded for every modulefile whose content is in this cache file
and for every virtual module recorded with ``virtual-module``: a module
without any record for this element does not define it. An element it does
not list is unknown: it has to be obtained by evaluating the modulefiles.
This command is not set when no static element is recorded.

Records are written in this order after ``static-elements``: those of the
files of the modulepath, like in a cache file without static elements, those
of the virtual modules, then the element records of all these modules. An
element record designates its module by name: it does not have to follow the
content record of this module. File records are thus produced the same way
whether static elements are recorded or not.

No static element is recorded for a modulefile that is not recorded with
``modulefile-content`` because of its limited access. What such modulefile
defines must not be disclosed to the users that cannot read it. It is
evaluated when cache is used, if current user can access it.

A directory added to :envvar:`PATH` has limited access if this directory or
one of its parent directories cannot be either read or searched by user that
builds cache or by other users. It is recorded with
``limited-access-cmd-directory``. Its content is not analyzed when cache is
built, even if user building cache is able to list it.

A directory that does not exist when cache is built is not recorded. Its
absence can only be stated if all its parent directories are accessible:
otherwise it is a directory with limited access.

In the other directories, a command can be executed by anyone if *other*
users are granted the right to execute the file. A file that only its owner
or its group can execute is recorded with ``limited-access-cmd``.

Hidden files are not recorded. A leading dot in the name of a file tells that
it is not meant to be seen: such a file is not a command the module exposes.

These records are designed to save work when cache is used (see `Cache
usage`_):

* Commands with limited access are recorded by name, like in a
  ``modulefile-cmd`` record, and grouped by directory. Searched command is
  looked up in these name lists without parsing any path name, and path name
  of a directory is written once whatever the number of commands recorded
  for it.
* Directories with limited access are recorded with a distinct command. Kind
  of each element is known without querying the file system.

This distinction follows what is done for modulefiles with
``limited-access-file`` and ``limited-access-directory`` cache commands. What
is recorded is the same whoever builds cache, and no information is disclosed
to users that cannot access it.

Following the rules of cache validity, adding new commands to the cache
format raises the minimal Modules version required to use a cache file that
contains them: ``5.8``. Cache files built with an empty
``cache_static_elements`` option do not contain these commands and keep the
current minimal version (``5.3``).

Aliases and functions per shell
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

The ``shell-cmd`` element records the aliases and functions a module
provides. These definitions depend on the shell the module is loaded into.
Some shells do not support functions, the code of a definition may be
valid for some shells only, and a modulefile may define different aliases or
functions depending on the shell. Names are thus recorded with the shells
they apply to.

A single cache command is used for both aliases and functions. For the
``cmd`` extra specifier it does not matter if a command is provided as an
alias or as a function: what matters is the shells it is available on. A
modulefile has at most one ``modulefile-shell-cmd`` record, which holds one
pair per name. A name appears once: the shell list it is paired with gathers
all the shells where it is defined, be it as an alias or as a function.

When cache is built, a modulefile is evaluated only once in ``scan`` mode,
for the shell :subcmd:`cachebuild` is run from. It is not evaluated again to
find what it defines on the other shells.

:mfcmd:`set-alias` and :mfcmd:`set-function` modulefile commands accept an
optional *shell* argument: the list of the shells the definition is made for.
When set, this list is recorded as the shell list paired with the name. The
single evaluation made when cache is built this way describes what modulefile
provides on every shell. Record is a single line in cache file, wrapped here
to fit::

    modulefile-shell-cmd foo/1.0 {sh bash ksh zsh fish pwsh csh tcsh}\
       foo-setup {sh bash ksh zsh fish pwsh} foo

Without this argument, nothing tells on which shells the definition is valid:
name is recorded paired with the sole shell cache is built from.

* The shells unable to define an alias or a function, or to run it from
  ``exec-cmd``, are left out of the recorded list. For instance, a function
  is never recorded for *csh* or *tcsh*, where :mfcmd:`set-function` has no
  effect.
* A definition without a shell list is not recorded when cache is built from
  a scripting language, where an alias or a function cannot be run by
  ``exec-cmd``.

As a consequence, the records of the definitions made without a shell list
depend on the shell cache is built from. Users running another shell do not
find them in cache. If modulefiles contain such definitions, or if they test
the current shell, cache has to be built from the shell most users rely on.

Virtual modules
^^^^^^^^^^^^^^^

A virtual module, defined with the :mfcmd:`module-virtual` command in an rc
file, is a module name associated to a file that may be located anywhere.
Cache file does not hold a ``modulefile-content`` record under this name, but
a search evaluates this module like the others. If only the modulefiles of
the modulepath were described, a modulepath defining virtual modules would
still require evaluations. Static elements of virtual modules are thus
recorded too.

The rc files of a modulepath are evaluated when its cache is built, so the
virtual modules they define are known. Each of them is evaluated in ``scan``
mode, under its name and from the file it targets. A ``virtual-module``
record designates the module and its elements are recorded with the same
commands as those of a modulefile. No word in the name of this command tells
that it relates to static elements: a virtual module recorded in a cache file
is the one defined when this cache is built.

The file targeted is not part of the record. Static elements are recorded
based on the resolution made when cache is built: those of a virtual module
are the elements of the file it targets for the user building cache. Rc files
are evaluated again by each user when cache is used and their code may make
this virtual module target another file. What is recorded for its name is
used all the same (see `Limits`_).

Static elements are recorded by module name and a virtual module takes the
place of the modulefile it is named like. Following the same resolution, the
elements recorded under this name are those of the virtual module. Content of
the modulefile is still recorded with ``modulefile-content``.

Content of the file targeted is not recorded, unless this file is a
modulefile of the modulepath, which has its ``modulefile-content`` record.
Like when no static element is recorded, this file is read when cache is
used: to check that it is a valid modulefile once the rc file defining the
virtual module is evaluated, then to load the module. A virtual module whose
file does not exist anymore is thus not part of a search result, whatever is
recorded for it.

FUTURE: content of the files targeted by virtual modules may be recorded to
save these file reads, if a need is expressed for modulepaths defining many
virtual modules that target files located elsewhere.

Following the principle applied to modulefiles, what only some users can
access is not disclosed and what is recorded is the same whoever builds
cache. A virtual module is recorded if:

* The rc file defining it is recorded with ``modulerc-content``. Virtual
  modules defined by an rc file with limited access only exist for the users
  able to read this file.
* The file it targets is a valid modulefile that anyone can read: either it
  is a modulefile of the modulepath whose content is recorded, or neither
  this file nor one of its parent directories has limited access. This
  cannot be tested on Windows platform, where file is considered readable by
  anyone.

The other virtual modules are evaluated when cache is used, like those
defined in the global or user rc files, which are not part of a modulepath.
Unless they are named like a modulefile whose content is recorded: the
elements of this modulefile are recorded under their name and are used for
every user.

Enabled modulepaths
^^^^^^^^^^^^^^^^^^^

The ``use`` element records the modulepaths a modulefile enables, either with
the ``module use`` command or by adding them to :envvar:`MODULEPATH` with
:mfcmd:`append-path` or :mfcmd:`prepend-path`. It is what is collected for the
``use`` extra specifier (see :ref:`extra-match-search`).

Modulepaths are recorded like they are collected by the ``scan`` evaluation:
in their absolute path form, once the references to environment variables
they contain are resolved. A recorded modulepath does not contain any
reference to a variable. Like the other static elements, it is determined
when cache is built: a reference is resolved with the value the variable has
for the user building cache. A modulepath that depends on a variable whose
value differs from one user to another (like ``HOME``) is thus recorded for
this user only.

Cache usage
^^^^^^^^^^^

When the cache file of a modulepath is used, the elements listed by its
``static-elements`` command are known for the modulefiles and the virtual
modules it describes:

* ``cmd``: names of the ``modulefile-cmd`` record of the modulefile, names of
  its ``limited-access-cmd`` record whose file current user can execute, and
  commands that current user can execute in the directories of its
  ``limited-access-cmd-directory`` record
* ``shell-cmd``: names of its ``modulefile-shell-cmd`` record whose shell
  list contains current shell
* ``use``: modulepaths of its ``modulefile-use`` record

File tests are limited to the elements with limited access. When a command is
searched:

* A file is tested for a ``limited-access-cmd`` record only if this command
  is part of one of its name lists: the file named after the command in the
  directory this list is paired with.
* In each directory of a ``limited-access-cmd-directory`` record, only the
  entry named after this command is tested (see `Directory analysis`_).
* The other directories that modulefiles add to :envvar:`PATH` are not
  analyzed.

What is read from cache file is kept in structures indexed by modulepath and
module name: a file found in two modulepaths, one located in the other, is a
different module in each of them. When a search needs the ``shell-cmd`` or
``use`` elements, they are copied into the ``g_scanModuleElt`` structure
where the ``scan`` evaluation records what modulefiles define. Command names
are not copied: a module may provide hundreds of them and a search only looks
for the few names set in its query. The filtering step of the ``cmd`` extra
specifier looks up each of these names in the records of each module
described by cache file, in addition to the directories collected by ``scan``
evaluations.

These modulefiles are evaluated in ``scan`` mode only if the search requires
something that is not recorded:

* The ``cmd`` extra specifier requires both ``cmd`` and ``shell-cmd``
  elements. If only ``cmd`` is recorded, modulefiles are evaluated to get
  their aliases and functions, but their directories are not analyzed.
* The ``use`` extra specifier and the collect of modulepaths made by
  :subcmd:`spider` sub-command require the ``use`` element.
* A variant in search query, the report of variants or provided aliases and
  the other extra specifiers always require a ``scan`` evaluation.

As a result, when ``cmd``, ``shell-cmd`` and ``use`` elements are recorded,
``exec-cmd`` finds the modules providing a command without evaluating any
modulefile of the cached modulepaths. Evaluation is still needed for the
modulepaths that have no cache file or whose cache file does not contain
these elements, for the modulefiles with limited access and for the virtual
modules that are not recorded.

Forbidden modules are left out when cache file is used, not when it is built.
Rc files tell which modules are forbidden for the user evaluating them, at
the time they are evaluated: a module may be forbidden for some users or for
a period of time only. :subcmd:`cachebuild` thus records the static elements
of a module even if it is forbidden for the user building cache. A search
skips a module forbidden for current user, whether this module would be
evaluated or is described by cache file.

Limits
^^^^^^

* Static elements are the result of the ``scan`` evaluation made by the user
  building cache, for the shell cache is built from. Unlike modulefile
  content, which is evaluated by each user, they do not adapt if modulefile
  code leads to different directories, aliases, functions or modulepaths
  depending on who evaluates it or on the shell used.
* Elements are recorded for a module name as this name is resolved for the
  user building cache. They are used for every user, even if rc file code
  makes a virtual module target another file depending on who evaluates it,
  or if this name designates a modulefile for some users and a virtual module
  for others.
* A command added to or removed from a directory after cache build is not
  seen until cache is built again, unless this directory has limited access.
* Commands provided through aliases and functions are only known from cache
  by the users of the shell cache is built from (see `Aliases and functions
  per shell`_).
* A command whose name starts with a dot is not found in a directory whose
  commands are recorded, as hidden files are left out. It is found by the
  directory analysis, which is made when this directory has limited access
  or when no cache is used.
* Recorded command names are compared exactly. On a file system that ignores
  letter case, a name written with another case than the file name is found
  by the directory analysis but not among the commands recorded.

Windows platform
----------------

The ``cmd`` extra specifier, the ``exec-cmd`` sub-command and the record of
the ``cmd`` and ``shell-cmd`` elements in cache files are not supported on
Windows platform:

* an error is returned when the ``cmd`` extra specifier is set in a search
  query
* ``exec-cmd`` returns an error
* the ``cmd`` and ``shell-cmd`` elements are left out of the elements to
  record when cache is built

FUTURE: support may be added for this platform if a need is expressed for
it. What follows describes what has to be taken into account then. It comes
from the documentation of the *cmd* and *pwsh* shells, which are those
supported on this platform, and from the source code of PowerShell and Tcl.
It has not been tested on a Windows system.

:envvar:`PATH` is also the variable defining where commands are searched on
Windows, with ``;`` as path separator. Differences are in the way a file of
these directories is determined to be a command:

* There is no execution permission. A file is a command if its extension is
  listed in the ``PATHEXT`` environment variable. Its default value is
  ``.COM;.EXE;.BAT;.CMD;.VBS;.VBE;.JS;.JSE;.WSF;.WSH;.MSC``.
* A command is usually typed without its extension: ``foo`` designates
  :file:`foo.exe` or :file:`foo.bat`. When searched name has no extension, it
  has to be matched against file names with each extension of ``PATHEXT``
  appended. When it has one, the exact file name is searched.
* On *pwsh*, files with the ``.ps1`` extension are also commands, even if
  this extension is not part of ``PATHEXT``.
* Match is case insensitive.

Both ``/`` and ``\`` are directory separators on this platform. Tcl file
commands follow the rules of the platform they run on, so a name holding one
of these characters is recognized there as a path name.

``file executable`` Tcl command cannot be used for the directory analysis on
this platform. It does not look at ``PATHEXT``: it returns true for any
directory and for the files whose extension is ``.exe``, ``.com`` or
``.bat``, plus ``.cmd`` starting Tcl 8.6.6. Test has to be based on file
existence and ``PATHEXT`` value, like done by the ``auto_execok`` Tcl
command.

Nothing else than :envvar:`PATH` is to be looked at for the commands a
modulefile provides through files:

* *cmd* searches the current directory before :envvar:`PATH`, which is not
  something a modulefile defines. *pwsh* does not search it.
* The *App Paths* registry key is used when a program is launched through
  the graphical shell. It is not consulted by *cmd* or *pwsh* when a command
  name is typed, and a modulefile cannot change it.

Aliases defined with :mfcmd:`set-alias` are rendered as ``doskey`` macros on
*cmd* and as functions on *pwsh*. Functions defined with
:mfcmd:`set-function` are supported on *pwsh* only. ``doskey`` macros are
expanded by the console on the command lines typed at the prompt. They cannot
be run from a batch program, which is what the :command:`module` command is
on *cmd*. An alias could not be run by ``exec-cmd`` there, so aliases are not
to be retained as provided commands on this shell.

``exec-cmd`` requires the shell functions and the batch files of this
platform to run the command line recorded:

* On *pwsh*, :subcmd:`autoinit` is not available on this platform. Shell
  functions are defined by the :file:`init/pwsh.ps1` initialization script,
  which has to run the command line recorded in ``_mlexec`` like the
  functions generated on Unix systems do.
* On *cmd*, the :file:`module.cmd` and :file:`ml.cmd` batch files would take
  the role of the shell function, with ``_mlexec`` defined as an environment
  variable, the only kind of variable of this shell. Double quotes are not
  removed by this shell: a command that is a batch file gets them as part of
  its arguments. Arguments of the command to run should thus only be quoted
  when they hold characters special to this shell.

The record of commands in cache files has to be adapted:

* Files to retain are those with an executable extension, as there is no
  execution permission to look at. ``PATHEXT`` value differs from one user to
  another and ``.ps1`` extension only counts on *pwsh*: extension of a
  recorded file has to be checked again when cache is used, against the
  ``PATHEXT`` value and the shell of current user. Searched name has to be
  matched case insensitively against the recorded names.
* Limited access cannot be tested on this platform, like for the modulefiles
  recorded in cache: all commands would be recorded with ``modulefile-cmd``.
* Hidden files, which are not recorded, are designated on this platform by a
  file attribute rather than by a leading dot in their name. Directory
  listing leaves them out the same way.

FUTURE: on *pwsh*, commands are also provided by the PowerShell modules found
in the directories listed in ``PSModulePath`` environment variable, which are
automatically imported when one of their commands is called. Looking at the
modulefiles that update this variable requires to analyze the content of
PowerShell modules.

Specific impact
---------------

* Without static elements in cache, a ``cmd`` search evaluates every
  modulefile of every modulepath, like any other extra match search on
  :subcmd:`spider`, then tests one file per directory collected. When
  ``command_not_found`` is enabled this cost is paid each time an unknown
  command is typed. Building cache with ``cmd``, ``shell-cmd`` and ``use``
  elements set in ``cache_static_elements`` is recommended on large module
  setups.
* Module selected by ``exec-cmd`` is loaded with the regular load mechanism.
  Requirements, conflicts and automated module handling apply. Loading it or
  one of its *via* modules may change the modules already loaded (for
  instance with :mconfig:`conflict_unload` enabled).
* Module to load is designated by its name and version once its *via* modules
  are loaded. If a module of the same name and version exists in another
  enabled modulepath of higher precedence, this other module is loaded.

.. vim:set tabstop=2 shiftwidth=2 expandtab autoindent:
