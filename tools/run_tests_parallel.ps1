# EventForge - run the test suite across several Godot processes at once (dev tool, Windows).
#
# The suite is ~600 independent test files that one process walks in 10-20 minutes. This splits
# the parallel-safe files into N shards (tests/run_tests.gd reads EVENTFORGE_TEST_SHARD), runs the
# shards concurrently, then runs the "tail" - the timing tests and the shared-state teardown tests -
# alone, because a loaded machine fails a budget for the wrong reason and a teardown test must not
# pull state from under a neighbour. A test joins the tail by DECLARING it (a `*BUDGET_MS*`,
# `PARALLEL_UNSAFE` or `NEEDS_OWN_CHECKOUT` constant), never by what its file is called. The verdict is the AND of every
# process's verdict, printed as the same literal line the serial runner prints, so greps keep working.
#
# A TEST FILE THAT NEVER RAN FAILS THE RUN. The shards between them cover every tests/*_test.gd, so
# one that appears in no shard's progress trail was not run at all - which is exactly what a fresh
# checkout or a rebase that brought new tests produces, silently, under a green verdict. The folder
# is held up against the trails at the end and any file nobody started is named.
#
# A RED RUN IS PRE-INVESTIGATED. When anything fails or crashes, tools/test_report.gd runs at the end
# and prints, per failing test, the assertion with its expected and its got, the files you changed
# that map to that test, and the line that runs it alone. A test that CRASHED prints no [FAIL] line
# at all - the runner's start/finish trail is what names it.
#
# Usage (from the repo root):
#   $env:GODOT = "<path to the Godot 4.7 console binary>"
#   powershell -File tools/run_tests_parallel.ps1            # shards = min(8, cores - 2)
#   powershell -File tools/run_tests_parallel.ps1 -Shards 4
#   powershell -File tools/run_tests_parallel.ps1 -Iterate   # see below; NEVER a verdict
#   powershell -File tools/run_tests_parallel.ps1 -Force     # ignore the stamped verdict below
#
# A green run STAMPS the working tree's content identity, and an identical tree gets that verdict
# printed back instead of run again. One run at a time, too: the suite holds a lock file for its
# duration and a second invocation waits, because two suites on one machine fail each other's perf
# budgets. Every green summary ends with the ten slowest tests, so suite growth polices itself.
#
# -Iterate is the ITERATION shape of this launcher, for use while a change is still moving: the
# tests tools/pick_tests.gd says your edits could have broken run FIRST, alone, and the run STOPS
# there if any of them fails. It reaches a red answer in seconds instead of minutes. It is not a
# verdict and must never be quoted as one - the committed verdict is the full blind run above.
# Logs land in .godot/test_logs/ (ignored by git); each shard's full output is kept there.
param(
	[int]$Shards = 0,
	[switch]$Iterate,
	[switch]$Force,
	[switch]$IdentityOnly,
	[int]$LockTimeoutMinutes = 30,
	[string]$Godot = $env:GODOT
)

$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path

# EVENTFORGE_TEST_ONLY IS A SINGLE-TEST FLAG AND MUST NOT REACH A FULL RUN. It is the documented way
# to run one test, it survives for the rest of a PowerShell session once set, and a shard that
# inherits it runs that one test and prints the same green verdict the whole suite prints - which
# then gets STAMPED as this tree's answer. So it is cleared here, before anything is launched, and
# the person who set it is told rather than left wondering where their single-test run went.
# -Iterate sets its own value below, after this point.
if ($env:EVENTFORGE_TEST_ONLY) {
	"note: EVENTFORGE_TEST_ONLY was set to '$env:EVENTFORGE_TEST_ONLY' - ignoring it; this launcher runs the whole suite."
	Remove-Item Env:\EVENTFORGE_TEST_ONLY -ErrorAction SilentlyContinue
}
# Same reasoning for a shard selector inherited from the caller: the launcher sets this per process.
Remove-Item Env:\EVENTFORGE_TEST_SHARD -ErrorAction SilentlyContinue

# THE RUN'S IDENTITY: the commit, plus everything the working tree says on top of it - the porcelain
# status, the full diff against HEAD (staged and unstaged both), and the CONTENT hash of every
# untracked file, because porcelain reports an untracked file by name only and a name does not change
# when the file does. It also carries the ENGINE the suite would run in: a verdict is a statement
# about code AND about the binary that executed it, so swapping Godot builds under an unchanged tree
# has to miss the stamp rather than inherit the old build's answer. One byte anywhere in that set
# gives a different identity, which is the whole point: the stamp below may only answer for the exact
# tree, and the exact engine, it was recorded on.
function Get-TreeIdentity {
	$head = & git -C $root rev-parse HEAD 2>$null
	if (-not $head) { return "" }
	$parts = @($head) + @(& git -C $root status --porcelain 2>$null) + @(& git -C $root diff HEAD 2>$null)
	foreach ($untracked in @(& git -C $root ls-files --others --exclude-standard 2>$null)) {
		$full = Join-Path $root $untracked
		if (Test-Path -PathType Leaf $full) { $parts += "$untracked $((Get-FileHash -Algorithm SHA256 $full).Hash)" }
	}
	# Path, size and write time rather than a content hash: the engine is a few hundred megabytes and
	# this runs on every invocation, while those three together separate any two builds a person has.
	$engine = "engine $Godot"
	if ($Godot -and (Test-Path -PathType Leaf $Godot)) {
		$binary = Get-Item $Godot
		$engine = "engine $($binary.FullName) $($binary.Length) $($binary.LastWriteTimeUtc.ToString('o'))"
	}
	$parts += $engine
	$bytes = [Text.Encoding]::UTF8.GetBytes(($parts -join "`n"))
	return ([BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($bytes))).Replace("-", "")
}

$identity = Get-TreeIdentity
if ($IdentityOnly) { $identity; exit 0 }   # the identity rule, asked directly (tests/verdict_stamp_test.gd)

if (-not $Godot) { Write-Error "Set `$env:GODOT to the Godot 4.7 console binary first."; exit 2 }
if ($Shards -lt 1) { $Shards = [Math]::Max(1, [Math]::Min(8, [Environment]::ProcessorCount - 2)) }
$logDir = Join-Path $root ".godot\test_logs"
New-Item -ItemType Directory -Force $logDir | Out-Null

# THE STAMP. A green run records the identity it was green FOR; an identical tree gets that verdict
# back instead of five more minutes of the same answer. Any difference at all misses, and -Force
# always runs. Machine-local, under .godot/, never committed.
$stampFile = Join-Path $root ".godot\verdict_stamp.txt"
if (-not $Force -and $identity -and (Test-Path $stampFile)) {
	$stamp = @(Get-Content $stampFile)
	if ($stamp.Count -ge 3 -and $stamp[0] -eq $identity) {
		$ago = [datetime]::UtcNow - [datetime]::Parse($stamp[1], $null, [Globalization.DateTimeStyles]::RoundtripKind)
		$minutes = [int][Math]::Round($ago.TotalMinutes)
		$stamp[2]
		"All tests passed."
		"(unchanged tree, stamped verdict from $minutes minutes ago - run with -Force to run it again.)"
		exit 0
	}
}

# THE SINGLE-FLIGHT LOCK. Two suites on one machine fail each other's perf budgets, and the red that
# produces looks exactly like a real regression. So a run holds this file exclusively and a second
# invocation waits for it rather than overlapping. The handle dies with the process, so a stale lock
# needs a holder that is gone: that one is broken with a note.
#
# The wait has a CEILING. A run that queues behind a holder which is alive but wedged would otherwise
# block forever with no output, and a suite that never answers is worse than one that says why.
# Notices go to the host, not the output stream: a function returns everything it prints, and the
# caller wants the open handle and nothing else.
# The same lock, as a function, because the tail takes a second one (below). Returns the open handle;
# the handle dies with the process, so a holder that is gone leaves a stale file this breaks with a note.
function Get-SuiteLock([string]$path, [string]$what) {
	$handle = $null
	$said = $false
	$giveUpAt = [datetime]::UtcNow.AddMinutes($LockTimeoutMinutes)
	while (-not $handle) {
		if ([datetime]::UtcNow -gt $giveUpAt) {
			Write-Host "${what}: still held after $LockTimeoutMinutes minutes - giving up rather than waiting silently."
			Write-Host "(the holder's pid is in $path; delete that file once you know the process is gone,"
			Write-Host " or pass -LockTimeoutMinutes to wait longer.)"
			exit 2
		}
		# Shared for READING, so a waiting run can say whose lock it is; a second writer is still refused,
		# which is the exclusion itself.
		try { $handle = [IO.File]::Open($path, "OpenOrCreate", "ReadWrite", "Read") }
		catch {
			$holder = @(Get-Content $path -ErrorAction SilentlyContinue)[0]
			if ($holder -match "^\d+$" -and -not (Get-Process -Id ([int]$holder) -ErrorAction SilentlyContinue)) {
				Write-Host "${what}: holder process $holder is gone - breaking the stale lock."
				Remove-Item $path -Force -ErrorAction SilentlyContinue
			} else {
				if (-not $said) { Write-Host "${what}: held by process $holder - waiting for it to finish."; $said = $true }
				Start-Sleep -Seconds 5
			}
		}
	}
	$handle.SetLength(0)   # a shorter pid must not leave the tail of a longer one behind
	$stamper = New-Object IO.StreamWriter($handle)
	$stamper.WriteLine($PID)
	$stamper.Flush()
	return , $handle
}

$lock = Get-SuiteLock (Join-Path $root ".godot\suite.lock") "suite lock"

# THE TAIL'S SECOND LOCK, in the USER folder. The lock above is per checkout, so two checkouts on one
# machine ran their timing tails at the same moment, and a hover budget that takes 1.6 ms alone
# failed at 3 ms and 3.6 ms beside the other one's. Every checkout of this project that keeps its
# name shares one user folder, and the folder is where every checkout can see the same file, so the
# tail takes its turn there. The shards do not: they only share the folder, and each test keeps its
# own files in a per-process folder, so two suites' shards can run side by side.
function Get-UserFolder {
	$name = "EventForge"
	$settings = Join-Path $root "project.godot"
	if (Test-Path $settings) {
		$line = Select-String -Path $settings -Pattern '^config/name="(.*)"' | Select-Object -First 1
		if ($line) { $name = $line.Matches[0].Groups[1].Value }
	}
	$base = if ($env:APPDATA) { Join-Path $env:APPDATA "Godot\app_userdata" } else { Join-Path $HOME ".local/share/godot/app_userdata" }
	return Join-Path $base $name
}

# The crash trail is read back at the end, so it starts empty: a trail left by a run that is not
# this one would otherwise be reported as this run's crash.
Remove-Item (Join-Path $root ".godot\test_progress\*.log") -ErrorAction SilentlyContinue
Remove-Item (Join-Path $root ".godot\test_progress\*.names") -ErrorAction SilentlyContinue
# The logs start empty for the same reason. tools/test_report.gd reads every .txt in that folder, so
# a log an earlier run left - the -Iterate stage's, when this run picked nothing to iterate, or a
# shard number this run does not have - was reported as this run's failure under shards that all
# said All tests passed.
Remove-Item (Join-Path $logDir "*.txt") -ErrorAction SilentlyContinue

# A test may print a [FAIL] line ON PURPOSE, to prove tools/test_report.gd formats one correctly.
# Such a line names itself with this marker, and is not counted as a failure here: a shard printing
# "2 fail" beside its own green verdict is exactly what teaches a reader to distrust the verdict
# line, and the verdict line is the only thing in this output that is always right.
$DeliberateProbeMarker = "deliberate_probe_not_a_failure"

function Count-Of([string]$text, [string]$needle) { ([regex]::Matches($text, [regex]::Escape($needle))).Count }

function Count-Failures([string]$text) {
	if (-not $text) { return 0 }
	@($text -split "`n" | Where-Object {
		$_.Contains("[FAIL]") -and -not $_.Contains($DeliberateProbeMarker)
	}).Count
}

function Run-Godot([string]$log, [string]$err) {
	Start-Process -FilePath $Godot -ArgumentList @("--headless", "--path", "`"$root`"", "--script", "tests/run_tests.gd") `
		-RedirectStandardOutput $log -RedirectStandardError $err -PassThru -WindowStyle Hidden
}

function Verdict-Of($job) {
	$out = (Get-Content $job.Log -Raw -ErrorAction SilentlyContinue) + "`n" + (Get-Content $job.Err -Raw -ErrorAction SilentlyContinue)
	$verdict = if ($out -and $out.Contains("All tests passed.")) { "green" } else { "RED" }
	@{ Verdict = $verdict; Pass = (Count-Of $out "[PASS]"); Fail = (Count-Failures $out) }
}

# One import up front so the shards never race each other on a cold .godot/ cache.
& $Godot --headless --path $root --import 2>&1 | Out-Null

# The iteration pass: what a change could plausibly have broken, first and alone.
if ($Iterate) {
	$picked = & $Godot --headless --path $root --script tools/pick_tests.gd 2>&1 |
		Where-Object { $_ -match "^\s{2}\S+_test$" } | ForEach-Object { $_.Trim() }
	if ($picked) {
		$log = Join-Path $logDir "iterate.txt"
		$err = Join-Path $logDir "iterate.err.txt"
		$env:EVENTFORGE_TEST_ONLY = ($picked -join ",")
		$job = @{ Process = (Run-Godot $log $err); Log = $log; Err = $err; Name = "impacted" }
		$job.Process.WaitForExit()
		Remove-Item Env:\EVENTFORGE_TEST_ONLY -ErrorAction SilentlyContinue
		$result = Verdict-Of $job
		"{0,-12} {1,-6} {2,6} pass {3,4} fail  {4}" -f "impacted", $result.Verdict, $result.Pass, $result.Fail, $log
		if ($result.Verdict -ne "green") {
			& $Godot --headless --path $root --script tools/test_report.gd
			"Some tests failed."
			"(-Iterate stopped at the impacted tests. This is NOT the verdict - run without it before committing.)"
			exit 1
		}
	} else {
		"impacted   none  (nothing changed, or git could not be reached)"
	}
}

$jobs = @()
for ($k = 0; $k -lt $Shards; $k++) {
	$log = Join-Path $logDir ("shard-$k.txt")
	$err = Join-Path $logDir ("shard-$k.err.txt")
	$env:EVENTFORGE_TEST_SHARD = "$k/$Shards"
	$jobs += @{ Process = (Run-Godot $log $err); Log = $log; Err = $err; Name = "shard $k/$Shards" }
	Start-Sleep -Seconds 2   # stagger the starts so no two processes open the project cache at once
}
Remove-Item Env:\EVENTFORGE_TEST_SHARD -ErrorAction SilentlyContinue
foreach ($job in $jobs) { $job.Process.WaitForExit() }

$tailLog = Join-Path $logDir "tail.txt"
$tailErr = Join-Path $logDir "tail.err.txt"
$userFolder = Get-UserFolder
New-Item -ItemType Directory -Force $userFolder | Out-Null
$userLock = Get-SuiteLock (Join-Path $userFolder "eventforge_suite_tail.lock") "tail lock"
$env:EVENTFORGE_TEST_SHARD = "tail"
$tail = Run-Godot $tailLog $tailErr
$tail.WaitForExit()
Remove-Item Env:\EVENTFORGE_TEST_SHARD -ErrorAction SilentlyContinue
$userLock.Dispose()

$allGreen = $true
$passes = 0; $fails = 0
foreach ($job in ($jobs + @(@{ Log = $tailLog; Err = $tailErr; Name = "tail" }))) {
	$result = Verdict-Of $job
	"{0,-12} {1,-6} {2,6} pass {3,4} fail  {4}" -f $job.Name, $result.Verdict, $result.Pass, $result.Fail, $job.Log
	$passes += $result.Pass; $fails += $result.Fail
	if ($result.Verdict -ne "green") { $allGreen = $false }
}
"total: $passes pass, $fails fail across $Shards shards + tail"
# The names tests wrote in the shared user folder outside their own per-process folder, unioned over the
# shards: a name two shards both saw (one wrote it, one watched it appear) is counted once. A warning
# today; the count only goes down.
$sharedNames = @{}
foreach ($file in (Get-ChildItem (Join-Path $root ".godot\test_progress") -Filter *.names -ErrorAction SilentlyContinue)) {
	foreach ($entry in @(Get-Content $file.FullName -ErrorAction SilentlyContinue)) { if ($entry.Trim()) { $sharedNames[$entry.Trim()] = $true } }
}
"shared user folder: $($sharedNames.Count) name(s) written outside the per-process folders (a warning until the count is zero)"
# The real-editor boot numbers, and any WARN past their tighter line, said under the verdict where
# they can be compared run to run instead of left inside the tail's log.
Get-Content $tailLog -ErrorAction SilentlyContinue | Where-Object { $_ -match "\[boot\]" } | ForEach-Object { $_.Trim() }

# A process that CRASHED reports no failure at all - its log simply stops. The trail the runner
# leaves is what turns that into a named test, so it is checked on every run, green or not.
$crashed = @()
$seconds = @{}
$started = @{}
foreach ($trail in (Get-ChildItem (Join-Path $root ".godot\test_progress") -Filter *.log -ErrorAction SilentlyContinue)) {
	$lines = @(Get-Content $trail.FullName -ErrorAction SilentlyContinue | Where-Object { $_.Trim() })
	if ($lines.Count -gt 0 -and $lines[-1].StartsWith("START ")) { $crashed += $lines[-1].Substring(6) }
	# The same trail carries each test's own milliseconds on its DONE line, so the slowest-ten footer
	# below costs one more match on a walk that was happening anyway.
	foreach ($line in $lines) {
		if ($line -match "^DONE (\S+) (\d+)$") { $seconds[$matches[1]] = [int]$matches[2] / 1000 }
		if ($line.StartsWith("START ")) { $started[$line.Substring(6)] = $true }
	}
}
if ($crashed.Count -gt 0) {
	"CRASHED (started, never finished): $($crashed -join ', ')"
	$allGreen = $false
}

# EVERY *_test.gd ON DISK HAS TO HAVE BEEN STARTED BY SOMEBODY. The shards between them cover the
# whole listing, so a test file that appears in none of their trails was not run at all - and a green
# verdict printed over it is a FALSE GREEN, which is the worst thing this launcher can say. It is
# what a fresh checkout or a rebase that brought new tests produces: the engine's caches have not
# seen the file yet and it is skipped without a word. Compared here, in the one place that can hold
# the FOLDER up against what the processes actually did, and the files are named rather than counted
# so the fix is obvious.
$onDisk = @(Get-ChildItem (Join-Path $root "tests") -Filter *_test.gd -ErrorAction SilentlyContinue |
	ForEach-Object { $_.Name })
$missed = @($onDisk | Where-Object { -not $started.ContainsKey($_) })
if ($missed.Count -gt 0) {
	"NEVER RAN (on disk, in no shard's trail): $($missed -join ', ')"
	"(import first: <godot> --headless --path . --import, plus one headless editor boot when a"
	" class_name is new, then run this again.)"
	$allGreen = $false
}

if (-not $allGreen) { & $Godot --headless --path $root --script tools/test_report.gd }

# THE SLOWEST TEN. No gate and no threshold: a list, every green run, so that a test which grows
# into a minute is noticed by whoever added it rather than by whoever bisects the suite next year.
if ($allGreen -and $seconds.Count -gt 0) {
	"slowest ten:"
	$seconds.GetEnumerator() | Sort-Object -Property Value -Descending | Select-Object -First 10 |
		ForEach-Object { "  {0,6}s  {1}" -f ([Math]::Round($_.Value, 1)), $_.Key }
}

# Asked again at the END: a tree edited while the suite ran was never green as a whole, so it gets
# no stamp rather than a stamp for a state half of the run never saw.
if ($allGreen -and $identity -and (Get-TreeIdentity) -eq $identity) {
	Set-Content -Encoding utf8 $stampFile @($identity, [datetime]::UtcNow.ToString("o"),
		"total: $passes pass, $fails fail across $Shards shards + tail")
}
$lock.Dispose()
if ($allGreen) { "All tests passed."; exit 0 } else { "Some tests failed."; exit 1 }
