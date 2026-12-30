#Requires -Version 5.1
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$AgentPath = Join-Path $PSScriptRoot 'Lucid-TestAgentV03.ps1'
if (-not (Test-Path -LiteralPath $AgentPath -PathType Leaf)) {
    throw 'V0.3 orchestrator is missing beside the backfill recovery tests.'
}

$tokens = $null
$parseErrors = $null
$agentAst = [System.Management.Automation.Language.Parser]::ParseFile(
    $AgentPath, [ref]$tokens, [ref]$parseErrors
)
if ($parseErrors.Count -gt 0) { throw 'V0.3 orchestrator must parse before backfill tests run.' }

$functionAst = $agentAst.Find({
    param($node)
    $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and
        $node.Name -eq 'Complete-BackfillState'
}, $true)
if ($null -eq $functionAst) { throw 'Complete-BackfillState function was not found in the V0.3 orchestrator.' }

$script:BackfillTestState = $null
$script:BackfillTestLogs = @()
$script:BackfillTestSaved = $false

function Read-AgentState {
    return $script:BackfillTestState
}
function Save-AgentState($State) {
    $script:BackfillTestState = $State
    $script:BackfillTestSaved = $true
}
function Write-AgentLog([string]$Message) {
    $script:BackfillTestLogs += $Message
}

. ([ScriptBlock]::Create($functionAst.Extent.Text))

function Reset-BackfillFixture(
    [string]$TaskId,
    [string]$Status,
    [string]$RunDirectory,
    [int]$Attempt,
    [string]$LastCommit = ''
) {
    $script:BackfillTestState = [pscustomobject]@{
        current_task_id = $TaskId
        status = $Status
        run_directory = $RunDirectory
        run_attempt = $Attempt
        last_uploaded_commit = $LastCommit
    }
    $script:BackfillTestLogs = @()
    $script:BackfillTestSaved = $false
}

$baseTask = 'stage28-clearcoat-roughness-ab-20261229'
$attemptTask = $baseTask + '-attempt-02'
$attemptRun = 'C:\CI\LucidRuns\' + $attemptTask
$oldRun = 'C:\CI\LucidRuns\' + $baseTask + '-attempt-01'
$commitA = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa'
$commitB = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb'

# 1. Exact run directory plus base task identity completes a verified upload.
Reset-BackfillFixture $baseTask 'CAPTURE_FAILED_PRESERVED' $attemptRun 2
$result = Complete-BackfillState -RunDirectory $attemptRun -ReportTaskId $attemptTask -CommitSha $commitA
if (-not $result -or $script:BackfillTestState.status -ne 'COMPLETED' -or
    $script:BackfillTestState.last_uploaded_commit -cne $commitA -or -not $script:BackfillTestSaved) {
    throw 'Backfill test failed: exact run/task identity was not completed.'
}
Write-Output 'BACKFILL_TEST_EXACT_RUN_COMPLETED'

# 2. A different task ID must never be promoted.
Reset-BackfillFixture 'different-task-id' 'CAPTURE_FAILED_PRESERVED' $attemptRun 2
$result = Complete-BackfillState -RunDirectory $attemptRun -ReportTaskId $attemptTask -CommitSha $commitA
if ($result -or $script:BackfillTestState.status -ne 'CAPTURE_FAILED_PRESERVED' -or
    -not ($script:BackfillTestLogs -match 'TASK_ID_MISMATCH')) {
    throw 'Backfill test failed: mismatched task identity was not rejected and diagnosed.'
}
Write-Output 'BACKFILL_TEST_TASK_MISMATCH_REJECTED'

# 3. A stale path may be reconciled only when the persisted attempt number matches.
Reset-BackfillFixture $baseTask 'CAPTURE_FAILED_PRESERVED' $oldRun 2
$result = Complete-BackfillState -RunDirectory $attemptRun -ReportTaskId $attemptTask -CommitSha $commitB
if (-not $result -or $script:BackfillTestState.status -ne 'COMPLETED' -or
    $script:BackfillTestState.run_directory -cne $attemptRun -or
    $script:BackfillTestState.last_uploaded_commit -cne $commitB -or
    -not ($script:BackfillTestLogs -match 'RUN_PATH_RECONCILED')) {
    throw 'Backfill test failed: matching attempt path was not safely reconciled.'
}
Write-Output 'BACKFILL_TEST_MATCHED_ATTEMPT_PATH_RECONCILED'

# 4. A different attempt number must not be reconciled.
Reset-BackfillFixture $baseTask 'CAPTURE_FAILED_PRESERVED' $oldRun 1
$result = Complete-BackfillState -RunDirectory $attemptRun -ReportTaskId $attemptTask -CommitSha $commitA
if ($result -or $script:BackfillTestState.status -ne 'CAPTURE_FAILED_PRESERVED' -or
    -not ($script:BackfillTestLogs -match 'RUN_DIRECTORY_MISMATCH')) {
    throw 'Backfill test failed: mismatched attempt number was not rejected and diagnosed.'
}
Write-Output 'BACKFILL_TEST_ATTEMPT_MISMATCH_REJECTED'

# 5. An unrelated state such as STAGING must not be promoted.
Reset-BackfillFixture $baseTask 'STAGING' $attemptRun 2
$result = Complete-BackfillState -RunDirectory $attemptRun -ReportTaskId $attemptTask -CommitSha $commitA
if ($result -or $script:BackfillTestState.status -ne 'STAGING' -or
    -not ($script:BackfillTestLogs -match 'STATUS_NOT_RECOVERABLE')) {
    throw 'Backfill test failed: non-recoverable status was not rejected and diagnosed.'
}
Write-Output 'BACKFILL_TEST_NONRECOVERABLE_STATUS_REJECTED'

# 6. Repeating the same verified completion is idempotent.
Reset-BackfillFixture $baseTask 'COMPLETED' $attemptRun 2 $commitA
$result = Complete-BackfillState -RunDirectory $attemptRun -ReportTaskId $attemptTask -CommitSha $commitA
if (-not $result -or $script:BackfillTestSaved) {
    throw 'Backfill test failed: an already-completed task was not handled idempotently.'
}
Write-Output 'BACKFILL_TEST_ALREADY_COMPLETED_IDEMPOTENT'
Write-Output 'V03_BACKFILL_STATE_UNIT_TESTS_OK'
