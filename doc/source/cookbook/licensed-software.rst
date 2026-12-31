.. _licensed-software:

Integrate licensed software with license servers and Slurm
==========================================================

Commercial software often gets its licenses from a server (FlexLM, RLM, ...),
whose location is set by the modulefile in an environment variable. When jobs
are run with `Slurm`_, licenses are also declared there, so that a job only
starts when enough of them are left.

These two systems do not know each other: Slurm counts the licenses *requested*
by jobs, whereas the license server counts the tokens *used* by the software. If
users forget to request the license, Slurm starts jobs that fail for lack of
token.

This recipe describes how to set both of them from a single file and how to
ensure that jobs loading a licensed module have requested the corresponding
Slurm license.

.. _Slurm: https://slurm.schedmd.com/licenses.html

Implementation
--------------

All the information on licenses is gathered in :file:`licenses.tcl`: the
products with their server and Slurm license name, the policy to apply, the way
to query each kind of license server and the procedures using them.

.. literalinclude:: ../../example/licensed-software/licenses.tcl
   :language: tcl
   :caption: licenses.tcl

Modulefiles share the :file:`use-license.tcl` code, which:

* selects the license server depending on the groups of the user
* refuses to load the module in a job that did not request the Slurm license, or
  only warns about it, depending on the policy set in :file:`licenses.tcl`
* adds license usage to the :subcmd:`help` of the module
* lists the Slurm licenses to request in the ``SITE_SLURM_LICENSES`` environment
  variable
* requires the ``licenses`` module

.. literalinclude:: ../../example/licensed-software/use-license.tcl
   :language: tcl
   :caption: use-license.tcl

The modulefile of each version only has to name the product:

.. literalinclude:: ../../example/licensed-software/modulefiles/foo/1.0
   :language: tcl
   :caption: foo/1.0

The ``licenses`` module is automatically loaded as a dependency of the licensed
modules and unloaded with the last of them. It defines the ``sbatch-licenses``
and ``srun-licenses`` aliases, which submit a job with the licenses of all
loaded modules. Its variants select when license servers are queried, through environment variables read by
the licensed modules:

.. literalinclude:: ../../example/licensed-software/modulefiles/licenses
   :language: tcl
   :caption: licenses

**Compatible with Modules v5.6+ and Slurm 23.02+**

.. warning::

   Older Slurm versions do not set the ``SLURM_JOB_LICENSES`` environment
   variable in jobs. With them, all jobs are seen as not having requested their
   license: set ``site_slurm_check`` to ``off``.

Installation
------------

Copy the files to a location readable by all users, then replace
:file:`/path/to/licenses` by this location in :file:`use-license.tcl` and in the
modulefiles:

.. parsed-literal::

    :ps:`$` cp example/licensed-software/\*.tcl /path/to/licenses
    :ps:`$` cp example/licensed-software/check-slurm-licenses /path/to/licenses
    :ps:`$` cp example/licensed-software/modulefiles/licenses /path/to/modulefiles

Adapt :file:`licenses.tcl` to your products. The names set with ``slurm`` should
be those declared in Slurm, either in :file:`slurm.conf` or, for the licenses
shared between clusters, with :command:`sacctmgr`:

.. code-block:: none

    Licenses=foo:10

Names of remote licenses include their server, like ``bar@flexdb``.

Then check that all names are known by Slurm. Run this script again, for
instance from a cron job, to detect later differences:

.. parsed-literal::

    :ps:`$` /path/to/licenses/check-slurm-licenses
    bar: license 'bar\@flexdb' is not declared in Slurm

Provide the procedures from siteconfig
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

Sourcing :file:`licenses.tcl` does not require to change the configuration of
Modules. If you administrate it, procedures can instead be made available to all
modulefiles by a site-specific configuration script, with
:sitevar:`modulefile_extra_cmds`:

.. literalinclude:: ../../example/licensed-software/siteconfig.tcl
   :language: tcl
   :caption: siteconfig.tcl

Add this code to the :file:`siteconfig.tcl` file of your installation or to an
additional script designated by the :mconfig:`extra_siteconfig` option. The file
is then read once per :command:`module` command rather than once per licensed
module, and :file:`use-license.tcl` does not source it anymore.

If your modulefiles only need values, expose variables to them with
:sitevar:`modulefile_extra_vars`:

.. code-block:: tcl

    set modulefile_extra_vars {license_server 27000@lic.example.com}

Procedures exposed this way should only return values. Commands changing the
environment, like :mfcmd:`setenv`, are not reverted at unload if they are called
from a procedure of the siteconfig script. See also the
:ref:`expose-procs-to-modulefiles` recipe.

Usage example
-------------

On a login node, the module loads normally and tells what to request:

.. parsed-literal::

    :ps:`$` module load foo/1.0 bar
    Loading foo/1.0
      Loading requirement: licenses{+query_on_help:-query_on_load}
    :ps:`$` echo $SITE_SLURM_LICENSES
    foo,bar\@flexdb
    :ps:`$` sbatch-licenses job.sh
    :ps:`$` srun-licenses foo-solver input.dat

Aliases are only available in interactive shells. In scripts, or with
:command:`salloc`, use the variable:

.. parsed-literal::

    :ps:`$` sbatch --licenses=$SITE_SLURM_LICENSES job.sh

When ``--licenses`` is given several times, Slurm only retains the last one. The
aliases thus supersede the licenses set by an ``#SBATCH`` line in the job script.

:subcmd:`help` queries the license server to report the current usage:

.. parsed-literal::

    :ps:`$` module help foo/1.0
    -------------------------------------------------------------------
    Module Specific Help for /path/to/modulefiles/foo/1.0:

    License server: 27000\@lic.example.com
    Users of FOO_SOLVER:  (Total of 10 licenses issued;  Total of 3 licenses in use)
    Submit jobs with option: --licenses=foo
    -------------------------------------------------------------------

If the job script loads the module but the license was not requested, load
fails:

.. parsed-literal::

    :ps:`$` module load foo/1.0
    Loading foo/1.0
      :sgrer:`ERROR`: This job did not request the 'foo' Slurm license
        Submit it with option: --licenses=foo
        Or load module first, then use sbatch-licenses or srun-licenses alias
      :sgrer:`ERROR`: Module evaluation aborted

A job script is not stopped by this error unless it checks the result of the
command, for instance with ``module load foo/1.0 || exit 1``.

Choose when the license server is queried
^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

By default the license server is only queried by :subcmd:`help`. Users change
this with the variants of the ``licenses`` module. With ``query_on_load``, usage
is reported when a licensed module is loaded, as a warning if no token is left:

.. parsed-literal::

    :ps:`$` module load licenses +query_on_load
    :ps:`$` module load foo/1.0
    Users of FOO_SOLVER:  (Total of 10 licenses issued;  Total of 3 licenses in use)

If the ``licenses`` module is already loaded, change its variants with:

.. parsed-literal::

    :ps:`$` module switch licenses +query_on_load

``-query_on_help`` disables the query made by :subcmd:`help`. As this
sub-command does not load dependencies, the ``licenses`` module has to be loaded
for its variants to apply. Site default is used otherwise.

Adapt to your site
------------------

Missing license policy
  Load fails by default. Set ``site_slurm_check`` to ``warn`` to only get a
  warning, for instance during a transition period, or to ``off``. Use
  ``slurm_check`` to set a different policy on a product.

Slurm licenses
  Declare in the Slurm configuration each license named by a ``slurm`` property,
  with the number of tokens jobs can use. Set it lower than what the license
  server provides if tokens are also used outside of Slurm. See the `Slurm`_
  documentation on licenses, then run :file:`check-slurm-licenses` to check the
  names.

License server queries
  Set the default value of the ``licenses`` variants with
  ``site_license_query_on``.

License pools
  Add groups to ``servers`` to direct their members to another server. Without
  ``default`` entry, users in none of the groups cannot load the module. To also
  hide it from them, see :ref:`hide-and-forbid-modules`.

License managers
  FlexLM and RLM servers are supported, as selected by the ``manager`` property
  of each product. For another kind of server, add an entry to
  ``site_license_query`` with the command to run and the regular expressions
  that select the lines to report and detect that no token is left. Products
  without ``manager`` are never queried.

License variable
  Prefer the variable specific to the vendor to ``LM_LICENSE_FILE``, which is
  shared by all FlexLM products: each loaded module would replace the server of
  the previous one.

Limits
------

* The check is made when the module is loaded. Jobs inherit the environment
  :command:`sbatch` is run from: if the module is already loaded there, loading
  it again in the job does nothing and nothing is checked. Start job scripts
  with ``module purge`` or submit them with ``--export=NONE``.
* Only the name of the license is checked, not the requested number, which
  depends on how the software is run: ``--licenses=foo:4``.
* Slurm does not know about the tokens used outside of its jobs. A job that
  requested its license may still not get a token.
* Querying the license server at load slows each load down, by up to the 5
  seconds of the timeout if server does not answer, and usage may have changed
  when software starts. Think twice before enabling it by default: a job array
  would send as many queries as it has tasks.
* This check helps users, it does not protect licenses. Users can set the
  variables by themselves: restrict access on the license server.

.. vim:set tabstop=2 shiftwidth=2 expandtab autoindent:
