.. _expose-procs-to-modulefiles:

Expose procedures and variables to modulefiles
==============================================

Same piece of code may be relevant for multiple modulefiles in your setup.
Sharing code (procedures and variables) is preferred to redefining it in each
modulefile. The following recipe describes an efficient way to define Tcl
procedures and variables that will be then available from the modulefile
evaluation context.

If you cannot change the configuration of Modules, code can instead be shared
in a file sourced by modulefiles, as described in the
:ref:`tips-for-code-reuse` recipe.

Implementation
--------------

Procedures and variables are defined in a :ref:`site-specific configuration
script<Site-specific configuration>`. This script is evaluated each time the
``module`` command is run. Modulefiles and modulercs are evaluated in separate
Tcl interpreters, so what the script defines is not visible from them unless
it is explicitly exposed.

Starting version 5.2 of Modules, the following variables can be set in the
site-specific configuration script to expose elements:

* :sitevar:`modulefile_extra_cmds`: procedures exposed to modulefiles
* :sitevar:`modulefile_extra_vars`: variables exposed to modulefiles
* :sitevar:`modulerc_extra_cmds`: procedures exposed to modulercs
* :sitevar:`modulerc_extra_vars`: variables exposed to modulercs

.. literalinclude:: ../../example/expose-procs-vars-to-modulefiles/siteconfig.tcl
   :language: tcl
   :caption: siteconfig.tcl
   :lines: 13-36

Exposed elements are set again before each evaluation: a modulefile that
changes them does not affect the modulefiles evaluated next.

**Compatible with Modules v5.2+**

Procedures changing the environment
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

Exposed procedures are executed in the main interpreter of
:file:`modulecmd.tcl`, not in the one of the modulefile. If such a procedure
directly calls a modulefile command like :mfcmd:`setenv`, the change is applied
whatever the evaluation mode: it is not reverted when the module is unloaded
and it is not reported by :subcmd:`display`.

Modulefile commands should be run through the interpreter of the modulefile
currently evaluated, whose name is returned by the
``getCurrentModfileInterpName`` procedure. This is what the ``mysitesetenv``
procedure does in the above script.

Variables depending on the evaluated module
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

Variables set with :sitevar:`modulefile_extra_vars` have the same value for all
modulefiles. Starting version 5.7 of Modules, a procedure can be registered with
the ``add-hook`` command to be called before each modulefile evaluation (see
:ref:`Hooks`). The :mhook:`before-modulefile-eval` event provides the name of
the module to this procedure, which can then define a specific value:

.. literalinclude:: ../../example/expose-procs-vars-to-modulefiles/siteconfig-hook.tcl
   :language: tcl
   :caption: siteconfig-hook.tcl
   :lines: 12-18

**Compatible with Modules v5.7+**

Modules 4.2 to 5.1
^^^^^^^^^^^^^^^^^^

On versions older than 5.2, exposing procedures requires to alter internal
variables of :file:`modulecmd.tcl`. Variables are exposed with the ``env``
global array, which holds environment variables. They are found set within
modulefile or modulerc evaluation context but are not exported to the
environment changes the :file:`modulecmd.tcl` script produces.

.. literalinclude:: ../../example/expose-procs-vars-to-modulefiles/siteconfig.tcl-4.2
   :caption: siteconfig.tcl-4.2
   :lines: 13-48

With this script, modulefiles get the value of the variable with
``$env(mysitevar)`` rather than ``$mysitevar``.

This script still works on newer versions. However, as it relies on internal
variables that may change, prefer the variables introduced in version 5.2 when
they are available.

**Compatible with Modules v4.2+**

Installation
------------

Create site-specific configuration directory if it does not exist yet:

.. parsed-literal::

    :ps:`$` mkdir \ |etcdir|

Then copy there the site-specific configuration script of this recipe:

.. parsed-literal::

    :ps:`$` cp example/expose-procs-vars-to-modulefiles/siteconfig.tcl \ |etcdir|\ /

On Modules version 5.7 or above, add the code relying on hooks if you need it:

.. parsed-literal::

    :ps:`$` cat example/expose-procs-vars-to-modulefiles/siteconfig-hook.tcl >> \ |etcdir|\ /siteconfig.tcl

If you currently use a version of Modules between 4.2 and 5.1, copy instead the
script specific to these versions:

.. parsed-literal::

    :ps:`$` cp example/expose-procs-vars-to-modulefiles/siteconfig.tcl-4.2 \ |etcdir|\ /siteconfig.tcl

.. note::

   If a site-specific configuration script already exists, add the code of this
   recipe to it rather than overwriting it.

.. note::

   Defined location for the site-specific configuration script may vary from
   one installation to another. To determine the expected location for this
   file on your setup, check the value of the ``siteconfig`` option on Modules
   version 4.3 or above:

   .. parsed-literal::

       :ps:`$` module config siteconfig

   On older version of Modules, check the ``modulecmd.tcl`` script:

   .. parsed-literal::

       :ps:`$` grep '^set g_siteconfig ' $MODULES_CMD

   Code can also be put in an additional script, designated by the
   :mconfig:`extra_siteconfig` option introduced in version 4.3. It helps to
   test the recipe without changing the configuration of other users:

   .. parsed-literal::

       :ps:`$` module config extra_siteconfig $HOME/siteconfig.tcl

The configuration script proposed should then be adapted to your needs:

* define your own procedures and add them to :sitevar:`modulefile_extra_cmds`
  and :sitevar:`modulerc_extra_cmds`
* define your own variables in :sitevar:`modulefile_extra_vars` and
  :sitevar:`modulerc_extra_vars`

With the script for versions 4.2 to 5.1, procedures are registered in the
``g_siteProcsToExposeToItrp`` list and variables are defined in the ``env``
array.

Usage example
-------------

The following examples rely on the :file:`siteconfig.tcl` script. Enable the
modulepath where the example modulefiles are located:

.. parsed-literal::

    :ps:`$` module use example/expose-procs-vars-to-modulefiles/modulefiles

Display one of the example modulefiles that makes use of the site-specific
procedure and variable defined in the :file:`siteconfig.tcl` script:

.. parsed-literal::

    :ps:`$` module show foo
    -------------------------------------------------------------------
    :sgrhi:`/path/to/modulefiles/foo/1`:

    :sgrcm:`setenv`          FOO1 sitevalue
    :sgrcm:`setenv`          FOO2 sitevarvalue
    -------------------------------------------------------------------

Load one example modulefile and check that the environment variables it
defines, which rely on the site-specific procedure and variable, are well set.
The ``sitevalue`` symbolic version is defined in a :file:`.modulerc` file with
the same procedure:

.. parsed-literal::

    :ps:`$` module load bar/sitevalue
    :ps:`$` echo $BAR1
    sitevalue
    :ps:`$` echo $BAR2
    sitevarvalue

The environment variable defined through the ``mysitesetenv`` procedure is
removed when module is unloaded:

.. parsed-literal::

    :ps:`$` module load baz
    :ps:`$` echo $SITE_BAZ
    value
    :ps:`$` module unload baz
    :ps:`$` echo ${SITE_BAZ-unset}
    unset

If the code of :file:`siteconfig-hook.tcl` is added to the script, the
``approot`` variable is set for each module:

.. parsed-literal::

    :ps:`$` module load qux
    :ps:`$` echo $QUX_ROOT
    /path/to/apps/qux/1

.. vim:set tabstop=2 shiftwidth=2 expandtab autoindent:
