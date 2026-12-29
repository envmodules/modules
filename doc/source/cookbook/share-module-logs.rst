.. _share-module-logs:

Share module logs with a support team
=====================================

The :ref:`log-module-command` recipe records module events in the system log,
which is mostly readable by administrators. The people who need these events
often have no such privilege: users who want to recall the modules they loaded
for a past run, or a support team investigating a problem they reported.

This recipe describes how to configure the :mconfig:`logger` option to make
logged events available to them.

Implementation
--------------

Several solutions are possible, depending on who should read the events and on
who can set the solution up:

.. list-table::
   :header-rows: 1
   :widths: 28 26 22 24

   * - Solution
     - Set up by
     - Readable by
     - Main limit

   * - `Journal of the user`_
     - The user, if the journal is persistent
     - The user
     - Local to each node

   * - `Shared directory`_
     - Support team and Modules administrator
     - The user and the team
     - Users can alter their own logs

   * - `HTTP server`_
     - Support team and Modules administrator
     - Depends on the server
     - Requires a service

   * - `System log routing`_
     - System administrator
     - The team
     - Requires root privileges once

All these solutions rely on the :mconfig:`logged_events` option to select the
events to record. Enable them all to get the automatically loaded dependencies
in addition to what users typed:

.. parsed-literal::

    :ps:`$` module config logged_events requested_cmd:requested_eval:auto_eval

The :mconfig:`logger` command is run by each :command:`module` command that
has events to log, with the identity and the privileges of the user. It
receives one event per line on its standard input. Its output is discarded and
a warning is reported if it exits with an error.

**Compatible with Modules v5.5+**

Journal of the user
-------------------

With the default :mconfig:`logger` command, events are sent to the system log.
On systems where it is handled by ``systemd-journald`` with a persistent
storage, each regular user has by default a private journal and can read it
without any privilege:

.. parsed-literal::

    :ps:`$` journalctl -t modules --since yesterday

If this is enough, only the :mconfig:`logged_events` option has to be set, for
everyone or by the users themselves. See the ``Storage`` and ``SplitMode``
options in `journald.conf`_ if no entry is found.

Members of the ``systemd-journal`` group can read the events of every user, but
also all the other system logs. The solutions below give access to the module
events only.

.. _journald.conf: https://www.freedesktop.org/software/systemd/man/latest/journald.conf.html

Shared directory
----------------

Events are written to a directory the support team can read. No root privilege
is required. The following script is used as :mconfig:`logger` command. It adds
the date, the host and a process number to each event, then writes them to one
file per user and host. Events are still sent to the system log.

.. literalinclude:: ../../example/share-module-logs/modlog
   :language: sh
   :caption: modlog

Installation
^^^^^^^^^^^^

A member of the support team, whose group is called ``support`` here, creates
the directory:

.. parsed-literal::

    :ps:`$` mkdir /shared/modlogs
    :ps:`$` chgrp support /shared/modlogs
    :ps:`$` chmod 3753 /shared/modlogs

With these permissions:

* the team can list the directory and read the files, as files get the group of
  the directory
* other users can create their own file, but can neither list the directory nor
  read or remove the files of others
* the owner of the directory can remove old files

Copy the script to a location available to all users:

.. parsed-literal::

    :ps:`$` cp example/share-module-logs/modlog /path/to/modlog

Then enable it for everyone by adding these lines to the :file:`initrc`
configuration file of the Modules installation:

.. code-block:: tcl

    module config logger {/path/to/modlog /shared/modlogs}
    module config logged_events requested_cmd:requested_eval:auto_eval

Enable for some users only
^^^^^^^^^^^^^^^^^^^^^^^^^^

Rather than logging the activity of everyone, users can be asked to enable logs
by themselves, for instance while their support request is processed. The
Modules installation is left untouched:

.. parsed-literal::

    :ps:`$` module config logger "/path/to/modlog /shared/modlogs"
    :ps:`$` module config logged_events requested_cmd:requested_eval:auto_eval

This applies to the current shell session. These commands can be added to the
shell startup file of the user to cover all sessions. They are refused if the
options are part of :mconfig:`locked_configs`.

One directory per user
^^^^^^^^^^^^^^^^^^^^^^

When users are few and known, like the members of a project, the team can
create a directory for each of them. No one else can then create files in the
shared directory:

.. parsed-literal::

    :ps:`$` chmod 2751 /shared/modlogs
    :ps:`$` mkdir -m 2750 /shared/modlogs/username
    :ps:`$` setfacl -m u:username:rwx /shared/modlogs/username

Add the ``-u`` option to the :mconfig:`logger` command to use these
directories: ``/path/to/modlog -u /shared/modlogs``. The file system has to
support POSIX access control lists.

Usage example
^^^^^^^^^^^^^

A user loads a module that has a dependency:

.. parsed-literal::

    :ps:`$` module load bar
    Loading :sgrhi:`bar/1.0`
      :sgrin:`Loading requirement`: qux/1.0

The support team, or this user, can then find what was typed and which
modulefiles were evaluated:

.. parsed-literal::

    :ps:`$` cat /shared/modlogs/username.hostname.log
    2026-12-29T17:56:16+0100 hostname modules[27017]: user="username" command="load" arguments="bar"
    2026-12-29T17:56:16+0100 hostname modules[27017]: user="username" mode="load" module="qux/1.0" specified="qux/1.0" modulefile="/path/to/modulefiles/qux/1.0" requested="0"
    2026-12-29T17:56:16+0100 hostname modules[27017]: user="username" mode="load" module="bar/1.0" specified="bar" modulefile="/path/to/modulefiles/bar/1.0" requested="1"

The team can also look for all the users of a module:

.. parsed-literal::

    :ps:`$` grep -h 'mode="load" module="qux/' /shared/modlogs/\*.log

HTTP server
-----------

If the team has access to a log platform that accepts HTTP requests, the
`curl`_ command can be used as :mconfig:`logger` command. Each
:command:`module` command sends one request, whose body contains one event per
line:

.. code-block:: tcl

    module config logger {curl -q -s --fail --connect-timeout 0.2 -m 0.5 -H Content-Type:text/plain --data-binary @- https://logs.example.com/modules}

The :command:`module` command waits for :command:`curl` to complete. If the
server does not answer, every :command:`module` command is delayed until
timeout then reports a warning. ``--connect-timeout`` and ``-m`` set in seconds
the time allowed to connect and for the whole request. Too low values lose
events when the server or the network is slow.

To never wait, use instead the following script, which sends the request in the
background:

.. literalinclude:: ../../example/share-module-logs/modpost
   :language: sh
   :caption: modpost

.. code-block:: tcl

    module config logger {/path/to/modpost https://logs.example.com/modules}

In return, no warning is reported when events cannot be sent. Events may also
be lost if the processes of the session are killed right after the
:command:`module` command, like at the end of a batch job.

Points to consider with this solution:

* events hold neither date nor host: the server has to record the time and the
  origin of each request
* the ``user`` field is declared by the client: configure authentication on the
  server if identity has to be trusted
* :command:`curl` is run by the user, who can therefore read any password or
  token it is given
* events are no longer sent to the system log

.. note::

   The :command:`logger` command can also send events to a remote syslog server
   with its ``-n`` and ``-P`` options, without encryption or authentication.

.. _curl: https://curl.se/docs/manpage.html

System log routing
------------------

If a system administrator can help, the system log service can copy module
events to a file readable by the team. The default :mconfig:`logger` command is
kept and users cannot alter the recorded events. Examples below rely on
`rsyslog`_.

The :command:`logger` command splits the events longer than 1 KiB, which happens
when many modules are loaded at once. Raise this limit by setting the
:mconfig:`logger` option to ``/usr/bin/logger -S 8k -t modules``.

Single host
^^^^^^^^^^^

Create the log file with the expected permissions. This has to be done first,
as the ``rsyslog`` service of some distributions is set up to only create files
that are private to root:

.. parsed-literal::

    :ps:`#` install -m 0640 -g support /dev/null /var/log/modules.log

.. note::

   On Ubuntu, the ``rsyslog`` service runs as the ``syslog`` user, which has to
   own the log files. Add the ``-o syslog`` option to the :command:`install`
   commands of this section and replace ``root`` by ``syslog`` in the
   :command:`logrotate` configuration.

Then add this rule in a :file:`.conf` file of the :file:`/etc/rsyslog.d`
directory and restart the ``rsyslog`` service:

.. code-block:: none

    if $programname == "modules" then {
       action(type="omfile" file="/var/log/modules.log" fileCreateMode="0640")
    }

Central log server
^^^^^^^^^^^^^^^^^^

On a cluster, the events of all nodes can be gathered on a central log server.
If logs are already centralized, only add the ``if`` rule of the server
configuration below to the existing one. Otherwise, make each node forward all
its logs to this server:

.. literalinclude:: ../../example/share-module-logs/rsyslog-node.conf
   :language: none
   :caption: /etc/rsyslog.d/loghost.conf on each node

The :command:`module` command is not slowed down if the server is unavailable:
logs are queued on the node by ``rsyslog`` and sent once the server is back. The
few events being sent may be lost if the node is stopped during this time.

On the server, create a directory and a log file the team can read:

.. parsed-literal::

    :ps:`#` install -d -m 2750 -g support /var/log/modules
    :ps:`#` install -m 0640 -g support /dev/null /var/log/modules/modules.log

The server copies module events to this file. All logs, module events included,
also go to another file for administrators, whose rotation has to be set up
separately:

.. literalinclude:: ../../example/share-module-logs/rsyslog-server.conf
   :language: none
   :caption: /etc/rsyslog.d/modules.conf on the server

Module logs are split by date with :command:`logrotate`. Choose a daily or a
weekly rotation depending on the volume of events:

.. literalinclude:: ../../example/share-module-logs/logrotate.conf
   :language: none
   :caption: /etc/logrotate.d/modules on the server

Previous files are named after their rotation date, like
:file:`modules.log-20261230`, and are compressed one rotation later.

Restart the ``rsyslog`` service on the server then on the nodes. The team can
access :file:`/var/log/modules` by connecting to the server, or through a
read-only export of this directory to the login nodes. Each event starts with
its date and the name of the node:

.. parsed-literal::

    :ps:`$` grep 'user="username"' /var/log/modules/modules.log
    :ps:`$` zgrep -h 'module="qux/' /var/log/modules/modules.log-\*.gz

Restrict access to the port of the server to the cluster nodes. Users of these
nodes can still forge events and node names. To only accept logs from the
``rsyslog`` service of the nodes, set up `TLS`_ with a certificate on each node
whose key is only readable by root.

.. _TLS: https://docs.rsyslog.com/doc/tutorials/tls.html
.. _rsyslog: https://docs.rsyslog.com/doc/configuration/modules/omfile.html

Privacy and limits
------------------

* Inform users that their activity is recorded and who can read it. Arguments
  of the :command:`module` commands are logged, which may reveal project names
  or paths.
* Define how long logs are kept and remove older ones.
* These logs help to understand a situation, they are not a proof. Users can
  change the :mconfig:`logger` option, forge events and, with a shared
  directory, modify their own file.
* A module that fails to load is not reported as such: only the command that was
  typed and the modulefiles evaluated are recorded.

.. vim:set tabstop=2 shiftwidth=2 expandtab autoindent:
