param(
    [string]$GameDir='C:\Program Files (x86)\World of Warcraft\_forever_',
    [string]$Layer='Game',
    [string]$Addon='WoWLander',
    [switch]$Launch,
    [switch]$LatestOnly
)
$ErrorActionPreference='Stop'
function Get-Keyboard {
    $client=[Net.Http.HttpClient]::new()
    $client.Timeout=[TimeSpan]::FromSeconds(3)
    try {
        $req=[Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::Post,'http://127.0.0.1:50051/api.KeyboardService/GetStatus')
        $req.Version=[version]'2.0'
        $req.VersionPolicy='RequestVersionExact'
        $req.Headers.TryAddWithoutValidation('TE','trailers') | Out-Null
        $req.Content=[Net.Http.ByteArrayContent]::new([byte[]]::new(5))
        $req.Content.Headers.ContentType='application/grpc'
        $resp=$client.SendAsync($req).GetAwaiter().GetResult()
        $resp.EnsureSuccessStatusCode() | Out-Null
        $bytes=$resp.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
        return $bytes
    } finally {$client.Dispose()}
}

function Read-Fields([byte[]]$b) {
    $i=0
    while ($i -lt $b.Length) {
        $tag=[int]$b[$i++]
        $kind=$tag -band 7
        if ($kind -notin 0,2) { throw 'Unsupported status field' }
        $n=0
        $shift=0
        do {
            if ($i -ge $b.Length -or $shift -gt 28) { throw 'Invalid status' }
            $v=[int]$b[$i++]
            $n=$n -bor (($v -band 127) -shl $shift)
            $shift+=7
        } while ($v -band 128)
        if ($kind -eq 2) {
            if ($n -lt 0 -or $n -gt $b.Length-$i) {throw 'Bad status size'}
            if ($n) {[pscustomobject]@{Number=$tag -shr 3;Data=$b[$i..($i+$n-1)]}}
            $i+=$n
        }
    }
}
function Get-Firmware {
    [byte[]]$packet=Get-Keyboard
    if ($packet.Length -lt 6 -or $packet.Length -gt 4096 -or $packet[0] -ne 0) {throw 'No status'}
    $board=Read-Fields $packet[5..($packet.Length-1)] | Where-Object Number -eq 2
    if (!$board) {throw 'No connected keyboard'}
    $fields=Read-Fields $board.Data
    $model=[Text.Encoding]::UTF8.GetString([byte[]]($fields | Where-Object Number -eq 1).Data)
    $ver=[Text.Encoding]::UTF8.GetString([byte[]]($fields | Where-Object Number -eq 2).Data)
    if ($model -notmatch 'Moonlander' -or $ver -cnotmatch '^([A-Za-z0-9]{4,16})/([A-Za-z0-9]{4,16})$') {throw 'No Oryx revision'}
    return $ver
}
# The named layer if the layout has one, otherwise the base layer.
function Select-Layer($revision) {
    $named=@($revision.layers | Where-Object title -eq $Layer)
    if ($named.Count -eq 1) {return $named[0]}
    return $revision.layers[0]
}
function Fetch-Layout($id,$revision) {
    if ($id -cnotmatch '^[A-Za-z0-9]+$' -or $revision -cnotmatch '^[A-Za-z0-9]+$') {throw 'Invalid ID'}
    $query='{layout(hashId:"'+$id+'",geometry:"moonlander",revisionId:"'+$revision+'"){hashId revision{hashId layers{title keys}}}}'
    $response=Invoke-RestMethod https://oryx.zsa.io/graphql -Method Post -ContentType 'application/json' -Body (@{query=$query}|ConvertTo-Json) -TimeoutSec 10 -MaximumRedirection 0
    $layout=$response.data.layout
    $rev=$layout.revision
    if ($response.errors -or $layout.hashId -cne $id -or $rev.hashId -cnotmatch '^[a-zA-Z0-9]{4,16}$' -or ($revision -ne 'latest' -and $revision -cne $rev.hashId)) {throw 'Unverified revision'}
    if ((Select-Layer $rev).keys.Count -ne 72 -or $rev.layers[0].keys.Count -ne 72) {throw 'Expected a 72-key Moonlander layout'}
    return $rev
}
function Convert-Key($tap) {
    if (!$tap) {return ''}
    if ($tap.macro) {return 'MACRO'}
    $key=[string]$tap.code
    if ($key -cnotmatch '^[A-Z0-9_]{1,48}$') {throw 'Unexpected keycode'}
    if ($key -eq 'MO') {return 'L'+[int]$tap.layer}
    $mods=$tap.modifiers
    $prefix=''
    if ($mods.leftCtrl -or $mods.rightCtrl) {$prefix+='CTRL-'}
    if ($mods.leftAlt -or $mods.rightAlt) {$prefix+='ALT-'}
    if ($mods.leftShift -or $mods.rightShift) {$prefix+='SHIFT-'}
    if ($mods.leftGui -or $mods.rightGui) {$prefix+='WIN-'}
    return $prefix+$key
}
function Render-Layout($revision,$source,$id) {
    $game=Select-Layer $revision
    $title=([string]$game.title) -replace '[^A-Za-z0-9 _-]',''
    $base=$revision.layers[0]
    $rows=for ($i=0;$i -lt 72;$i++) {
        $k=$game.keys[$i]
        if (!$k.tap -and !$k.hold -and !$k.doubleTap -and !$k.tapHold -or $k.tap.code -in 'KC_TRANSPARENT','KC_TRNS') {$k=$base.keys[$i]}
        $tap=Convert-Key $k.tap
        $hold=Convert-Key $k.hold
        if (!$tap -and !$hold) {$tap='NONE'}
        '  {"'+$tap+'","'+$hold+'"},'
    }
    if ($rows.Count -ne 72 -or @($rows | Where-Object {$_ -match 'KC_'}).Count -lt 10) {throw 'Incomplete layout'}
    return ('WoWLanderLayout={id="'+$id+'",revision="'+$revision.hashId+'",source="'+$source+'",layer="'+$title+'",keys={'+[Environment]::NewLine+($rows -join [Environment]::NewLine)+[Environment]::NewLine+'}}')
}
function Sync-Layout {
    $dest=Join-Path $GameDir "Interface\AddOns\$Addon"
    if (!(Test-Path (Join-Path $GameDir 'Wow.exe'))) {throw 'WoW installation missing'}
    if (!(Test-Path $dest)) {throw "Add-on folder not found: $dest"}
    $path=Join-Path $dest 'Layout.lua'
    $source='Keymapp'
    try {
        if ($LatestOnly) {throw 'Latest requested'}
        $id,$revision=(Get-Firmware).Split('/')
        $profile=Fetch-Layout $id $revision
        $content=Render-Layout $profile $source $id
    } catch {
        # Keymapp is not reachable, so look up the last synced layout on Oryx.
        if (!(Test-Path $path) -or [IO.File]::ReadAllText($path) -cnotmatch 'id="([A-Za-z0-9]+)"') {throw "Keymapp: $($_.Exception.Message)"}
        $id=$Matches[1]
        Write-Warning "Keymapp: $($_.Exception.Message). Using the latest version of layout $id from Oryx."
        $source='Oryx'
        $profile=Fetch-Layout $id 'latest'
        $content=Render-Layout $profile $source $id
    }
    if (!(Test-Path $path) -or [IO.File]::ReadAllText($path) -cne $content) {
        $temp=Join-Path $dest ([IO.Path]::GetRandomFileName())
        try {
            [IO.File]::WriteAllText($temp,$content,[Text.Encoding]::ASCII)
            [IO.File]::Move($temp,$path,$true)
        } finally {if (Test-Path $temp) {Remove-Item -LiteralPath $temp}}
    }
    Write-Host "WoWLander: synced $id/$($profile.hashId) ($((Select-Layer $profile).title)) from $source"
}
try { Sync-Layout } catch {
    Write-Warning "Sync failed. Keeping previous layout. $($_.Exception.Message)"
    if (!$Launch) {throw}
}
if ($Launch) {Start-Process -FilePath (Join-Path $GameDir 'Wow.exe') -WorkingDirectory $GameDir -WindowStyle Normal}

