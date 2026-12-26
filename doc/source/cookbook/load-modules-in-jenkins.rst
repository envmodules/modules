.. _load-modules-in-jenkins:

Load modules in Jenkins pipelines
=================================

Each ``sh`` step of a `Jenkins`_ pipeline runs in its own shell. Modules loaded
in one step are therefore lost in the next one, which requires to initialize
Modules and load the same modules again in every step.

This recipe describes how to provide a ``withModules`` pipeline step that loads
modules once for all the steps of a block.

.. _Jenkins: https://www.jenkins.io/

Implementation
--------------

The ``withModules`` step is defined in a Jenkins `shared library`_. It runs
:file:`modulecmd.tcl` on the agent with the ``json`` output mode (see
:ref:`JSON output`), then applies the environment variable changes described by
this output with the ``withEnv`` pipeline step:

.. literalinclude:: ../../example/load-modules-in-jenkins/vars/withModules.groovy
   :language: groovy
   :caption: vars/withModules.groovy

The first ``withModules`` block initializes Modules with the
:subcmd:`autoinit` sub-command, which sets the :envvar:`MODULEPATH` environment
variable and loads the modules enabled by default. The environment is restored
by Jenkins when the block ends, so there is nothing to unload.

The ``groovy`` shell supported by :file:`modulecmd.tcl` is not used here: it
targets standalone scripts. The Groovy code of a pipeline runs on the Jenkins
controller, whereas modules have to be loaded on the agent that executes the
``sh`` steps.

.. _shared library: https://www.jenkins.io/doc/book/pipeline/shared-libraries/

**Compatible with Modules v5.8+**

Installation
------------

Modules has to be installed on the agents. The ``withModules`` step relies on
the ``readJSON`` step, provided by the `Pipeline Utility Steps`_ plugin, which
has to be installed on Jenkins.

.. _Pipeline Utility Steps: https://plugins.jenkins.io/pipeline-utility-steps/

Copy the ``vars`` directory of this recipe at the root of a Git repository:

.. parsed-literal::

    $ cp -r example/load-modules-in-jenkins/vars /path/to/repository/

Adapt in :file:`vars/withModules.groovy` the location of
:file:`modulecmd.tcl`. If this location is not the same on every agent, set the
:envvar:`MODULES_CMD` environment variable in the *Node Properties* of the
agents that differ.

Commit the file, then declare the repository on Jenkins as a *Global Trusted
Pipeline Library* named ``modules``.

Usage example
-------------

``withModules`` takes the list of modules to load and the steps to run with
these modules loaded:

.. literalinclude:: ../../example/load-modules-in-jenkins/Jenkinsfile
   :language: groovy
   :caption: Jenkinsfile

Build fails if a module cannot be loaded and the error message is found in the
build log.

Blocks can be nested: the inner block adds its modules to those of the outer
block, which are the only ones left when the inner block ends.

.. code-block:: groovy

    withModules(['foo/1.0']) {
       withModules(['bar/2.1']) {
          sh 'make'      // foo/1.0 and bar/2.1 loaded
       }
       sh 'make check'   // only foo/1.0 loaded
    }

Limitations
-----------

* Only environment variable changes are applied. Shell aliases, shell functions
  and the other kinds of changes made by modulefiles are ignored.
* The :command:`module` command is not defined in the ``sh`` steps of the block.
* A variable set to an empty value by a modulefile is unset instead.
* A variable coming from the environment of the agent process can be changed but
  not unset.

.. vim:set tabstop=2 shiftwidth=2 expandtab autoindent:
