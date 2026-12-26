// Run body with the given modules loaded on the current agent
def call(List modules, Closure body) {
   // MODULESHOME is set once Modules is initialized, by an enclosing
   // withModules or by the environment of the agent
   if (env.MODULESHOME) {
      withEnv(modulecmd('load', modules), body)
   } else {
      withEnv(modulecmd('autoinit')) {
         withEnv(modulecmd('load', modules), body)
      }
   }
}

// Run modulecmd.tcl on the agent and translate the environment changes it
// describes into a withEnv list
private List modulecmd(String subcmd, List args = []) {
   def cmd = env.MODULES_CMD ?: '/usr/local/Modules/libexec/modulecmd.tcl'
   def words = [cmd, 'json', subcmd] + args
   def quoted = words.collect { "'" + it.replace("'", "'\\''") + "'" }
   // the shebang line stops Jenkins from tracing the command in build log
   def out = sh(returnStdout: true,
      label: (['module', subcmd] + args).join(' '),
      script: '#!/bin/sh\n' + quoted.join(' '))

   def changes = []
   for (line in out.readLines()) {
      def change = readJSON(text: line)
      if (change.op == 'setenv') {
         changes << "${change.name}=${change.value}".toString()
      } else if (change.op == 'unsetenv') {
         // withEnv unsets the variables whose value is empty
         changes << "${change.name}=".toString()
      }
   }
   return changes
}

// vim:set tabstop=3 shiftwidth=3 expandtab autoindent:
