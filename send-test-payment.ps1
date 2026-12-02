# Sends a simulated Bit notification to Make webhook 1 (what MacroDroid will do later).
# It asks for the webhook URL and the secret token each time, so no secrets are stored in this file.
#
# Ready-made test cases (numbers match the test plan in spec.md, section 11):
#   -Case roei        test 1   1.00 to רועי (first name only)          -> unrecognized
#   -Case shufersal   test 2   412.30 to שופרסל                        -> groceries
#   -Case pango       test 3   22.00 to פנגו                           -> parking
#   -Case piano       test 4   120.00 to שירה לייבל (rule exists)      -> extracurricular, >= 0.95
#   -Case piano2      (5.4)    240.00 to שירה לייבל (2 x typical)      -> extracurricular, ~0.9
#   -Case piano300    test 5   300.00 to שירה לייבל                    -> extracurricular, lower confidence
#   -Case dana        test 6   85.00 to דנה לוי (person, no rule)      -> unrecognized
#   -Twice            test 10  sends the same payload twice             -> only one row
#   -Case business    test 15  150.00 to דברים יפים בע"מ (web lookup)  -> category from the web, source = web
#
# Usage:  .\send-test-payment.ps1 -Case shufersal
#         .\send-test-payment.ps1 -Payee '...' -Amount '99.90'
param(
    [string]$Case   = '',
    [string]$Payee  = 'רועי',
    [string]$Amount = '1.00',
    [string]$Date   = (Get-Date).ToString('dd/MM'),
    [switch]$Twice
)

$cases = @{
    roei      = @('רועי', '1.00')
    shufersal = @('שופרסל', '412.30')
    pango     = @('פנגו', '22.00')
    piano     = @('שירה לייבל', '120.00')
    piano2    = @('שירה לייבל', '240.00')
    piano300  = @('שירה לייבל', '300.00')
    dana      = @('דנה לוי', '85.00')
    business  = @('דברים יפים בע"מ', '150.00')
}
if ($Case) {
    if (-not $cases.ContainsKey($Case)) { Write-Host "Unknown case '$Case'. Options: $($cases.Keys -join ', ')"; exit 1 }
    $Payee, $Amount = $cases[$Case]
}

$url = Read-Host 'Webhook URL'
$sec = Read-Host 'Secret token' -AsSecureString
$token = [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))

$fields = [ordered]@{
    token      = $token
    app        = 'bit'
    title      = 'קיבלו את הכסף שהעברת'
    text       = ('ההעברה שביצעת ל{0} בסך {1} ש"ח ב-{2} הושלמה בהצלחה!' -f $Payee, $Amount, $Date)
    arrived_at = (Get-Date).ToString('yyyy-MM-ddTHH:mm:sszzz')
}

$body = ($fields.GetEnumerator() | ForEach-Object { '{0}={1}' -f $_.Key, [uri]::EscapeDataString($_.Value) }) -join '&'
$bytes = [Text.Encoding]::UTF8.GetBytes($body)

Write-Host "Sending: $($fields.text)"
Invoke-RestMethod -Uri $url -Method Post -ContentType 'application/x-www-form-urlencoded; charset=utf-8' -Body $bytes
if ($Twice) {
    Start-Sleep -Seconds 20
    Write-Host "Sending the same payload again (duplicate test)"
    Invoke-RestMethod -Uri $url -Method Post -ContentType 'application/x-www-form-urlencoded; charset=utf-8' -Body $bytes
}
