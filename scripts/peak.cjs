// Loaded only by the benchmark. Node reports the child process high-water RSS in KiB.
const { writeSync } = require('node:fs')
process.on('exit', () => writeSync(2, '\npeakKiB=' + process.resourceUsage().maxRSS + '\n'))
