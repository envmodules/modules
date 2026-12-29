.. _only-deps:

Load only dependencies
======================

This design document describes the :option:`--only-deps` command line switch
that loads the dependencies of a module without loading the module itself.

The typical use is to rebuild or develop a software for which a module exists:
the environment this module relies on is wanted, but not the installed version
of the software.

Specification
-------------

- :option:`--only-deps` is accepted by the :subcmd:`load`, :subcmd:`try-load`
  and :subcmd:`load-any` sub-commands and by :command:`ml` when it loads
  modules

  - A switch composes with these sub-commands, their options and the module
    specification syntax, whereas a new sub-command would have to be declined
    for each of them
  - ``--only-deps`` is the name used by several package managers for the same
    concept

- It is not supported on the :mfcmd:`module` command within a modulefile, where
  the requirements to record for the evaluating module would be unclear

  - It is supported in the scripts evaluated by :subcmd:`source` sub-command,
    as their commands are considered typed by user

- Rules of a regular load apply: order, variants, conflicts, forbidden modules,
  :option:`--force` option and rollback if evaluation fails

  - Another version or variant of the target module already loaded is handled
    like any conflicting module: it is unloaded if :mconfig:`conflict_unload` is
    enabled, an error is raised otherwise
  - With :mconfig:`auto_handling` disabled, a missing :mfcmd:`prereq` is an
    error

- If target module is already loaded, it is unloaded

  - Modules depending on it are also unloaded if :mconfig:`auto_handling` is
    enabled, an error is raised otherwise
  - An error is raised if target module is sticky

- When several modules are specified, they are processed in sequence. As a
  consequence a module loaded as a dependency of the first one is unloaded if
  it is also specified afterward

- Modules directly required get the ``loaded`` tag

  - No loaded module depends on them, so with the ``auto-loaded`` tag they
    would be unloaded as useless requirement along with the first unloaded
    module that also requires them
  - When a requirement is a list of alternatives, only the first loaded one
    gets this tag
  - Modules they require themselves keep the ``auto-loaded`` tag

- Tags set with :option:`--tag` are applied to the directly required modules

- There is no counterpart to unload the dependencies, as the module they were
  loaded for is not recorded

Processing
----------

For each specified module:

#. Module is loaded like with a regular load. Nothing is done at this step if
   it is already loaded.
#. ``auto-loaded`` tag is removed from the modules it directly requires
#. Module is unloaded with a regular unload. Its dependencies are not useless
   requirements anymore, so they stay loaded.

If the unload fails, the changes made by the load are withdrawn.

Some unload mechanisms are adapted:

- A sticky module can be unloaded if it was not loaded beforehand
- Modules loaded with :mfcmd:`module load<module>` commands without being
  recorded as requirement (``--not-req`` option set or
  :mconfig:`implicit_requirement` disabled) are not unloaded. They keep the
  ``auto-loaded`` tag.

Load and unload evaluations are reported under a single *Loading dependencies
of* message block. An error occurring during one of these evaluations is
reported under its own block, and the failed load or unload is also mentioned
in the main block.

Limitations
-----------

Unloading a module does not exactly revert its load, so the environment
obtained may differ from the initial environment plus the dependencies:

* An environment variable set with :mfcmd:`setenv` or unset with
  :mfcmd:`unsetenv` by the target module does not get back the value it had
  before. If user has for instance defined ``CC`` and target module also sets
  it, ``CC`` is not defined anymore afterward.
* An alias or a function defined by user is removed if target module defines one
  with the same name
* Current working directory changed with :mfcmd:`chdir` is not restored
* Shell code output by the target modulefile with ``puts`` on ``stdout`` is
  executed, twice if output whatever the evaluation mode
* Dependencies loaded after a change made by the target module see this change.
  If they adapt to it, what they have defined is kept.
* Commands run by the target modulefile with :mfcmd:`system` or ``exec`` are
  executed on both evaluations unless evaluation mode is tested

A loaded module whose requirement on the target module was not satisfied, which
is only possible if it was forced, is unloaded: it is reloaded when target
module loads, then it depends on it.

Future work
-----------

These limitations could be lifted by evaluating the target modulefile in
isolation rather than loading then unloading it. This approach has been
prototyped and gives an environment only changed by the dependencies. It has
been set aside as it requires significantly more code within the evaluation
engine.

Target modulefile is evaluated in ``load`` mode, but its own changes are kept
apart from those of the modules it loads:

- Settings obtained without the changes of the target modulefile are saved on
  top of the settings stack, limited to those that lead to changes in shell
  environment
- Modulefile commands that change environment variables are run then recorded
- Prior running a modulefile command that may load or unload modules
  (:mfcmd:`prereq`, :mfcmd:`depends-on`, :mfcmd:`always-load`,
  :mfcmd:`conflict`, :mfcmd:`module`), saved settings are restored. Once this
  command is over, resulting settings are saved then recorded commands are run
  again, for the code of the modulefile that relies on them.
- Saved settings are restored at the end of the evaluation, which drops every
  change made by the target modulefile, including shell aliases, working
  directory or content sent to ``stdout``
- :mfcmd:`family` should be split in two parts: conflict definition and
  environment variable definition
- Modulepaths enabled by the target modulefile are applied to the saved
  settings, as they are needed to find dependencies, then disabled at the end
- Target module is never registered as loaded, so what has been recorded in
  memory for it (requirements, conflicts, variants, etc) should be cleared

With this approach a path element added by the target modulefile prior loading
a dependency is seen by the code of this modulefile ahead of the elements added
by the dependency, whereas it is the opposite on a regular load.

Collecting requirements from a ``scan`` evaluation then loading them is not a
suitable alternative: it would miss the requirements that depend on what is
loaded or defined at this point of the evaluation.

.. vim:set tabstop=2 shiftwidth=2 expandtab autoindent:
