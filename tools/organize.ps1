# atelier organize - wip の完成品を works\グループ\ へ移す
param([string]$ToolDir)

$ErrorActionPreference = 'Stop'

# エクスプローラーで選んだ既存フォルダを、手入力と同じ works からの相対パスにする。
function Get-PickedGroup {
    param([string]$WorksDir, [string]$Picked)
    $prefix = [IO.Path]::GetFullPath($WorksDir).TrimEnd('\') + '\'
    $path = [IO.Path]::GetFullPath($Picked).TrimEnd('\')
    if ($path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and
        [IO.Directory]::Exists($path)) {
        return $path.Substring($prefix.Length)
    }
}

function Select-GroupFolder {
    param($Owner, $Box, [string]$WorksDir)
    if (-not ('Atelier.FolderPicker' -as [type])) {
        Add-Type -Path (Join-Path $PSScriptRoot 'FolderPicker.cs')
    }

    # 入力済みの行はその場所、空欄は今回最後に選んだ場所から開く。
    $start = $WorksDir
    if ($Owner.Tag -and [IO.Directory]::Exists($Owner.Tag)) { $start = $Owner.Tag }
    $current = if ($Box.Tag) { $Box.Tag } else { $Box.Text -replace '[/／＼￥¥]', '\' }
    if ($current -and $current -notmatch '(^|\\)\.\.(\\|$)|[:*?"<>|]') {
        $candidate = [IO.Path]::Combine($WorksDir, $current.TrimStart('\'))
        if ([IO.Directory]::Exists($candidate)) { $start = $candidate }
    }

    $picked = [Atelier.FolderPicker]::Pick('works 内の保存先を選択', $start, $Owner.Handle)
    if (-not $picked) { return }
    $group = Get-PickedGroup -WorksDir $WorksDir -Picked $picked
    if (-not $group) {
        [void][System.Windows.Forms.MessageBox]::Show($Owner,
            "works の中にあるサブフォルダを選んでください。`n$WorksDir", 'atelier', 'OK', 'Information')
        return
    }
    $Owner.Tag = $picked
    $Box.Text = $group
    $Box.Tag = $group
    $Box.SelectionStart = $Box.TextLength
    $Box.ScrollToCaret()
}

# 全件を1枚の表で確認・編集するダイアログ。
# 戻り値: キャンセル時は $null、OK時は各行の { Use, Title, Genre, Picked } の配列（入力順）
function Show-OrganizeDialog {
    param([object[]]$Items, [string]$WorksDir)

    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'atelier'
    $form.MinimizeBox = $false
    $form.StartPosition = 'CenterScreen'
    $form.TopMost = $true
    $form.ClientSize = New-Object System.Drawing.Size(812, 442)
    $form.Font = New-Object System.Drawing.Font('Meiryo UI', 9.5)

    $tips = New-Object System.Windows.Forms.ToolTip
    $tips.AutoPopDelay = 15000
    $headLabel = New-Object System.Windows.Forms.Label
    $headLabel.Text = '整理する原稿にチェックを入れ、保存先を「参照」で選ぶか、直接入力してください。'
    $headLabel.Location = New-Object System.Drawing.Point(15, 12)
    $headLabel.AutoSize = $true
    $form.Controls.Add($headLabel)

    # 列見出し
    $fileHead = New-Object System.Windows.Forms.Label
    $fileHead.Text = '原稿（更新日）'
    $fileHead.Location = New-Object System.Drawing.Point(53, 40)
    $fileHead.AutoSize = $true
    $fileHead.Font = New-Object System.Drawing.Font('Meiryo UI', 8.25)
    $fileHead.ForeColor = [System.Drawing.SystemColors]::GrayText
    $form.Controls.Add($fileHead)
    $titleHead = New-Object System.Windows.Forms.Label
    $titleHead.Text = 'タイトル'
    $titleHead.Location = New-Object System.Drawing.Point(282, 40)
    $titleHead.AutoSize = $true
    $titleHead.Font = New-Object System.Drawing.Font('Meiryo UI', 8.25)
    $titleHead.ForeColor = [System.Drawing.SystemColors]::GrayText
    $form.Controls.Add($titleHead)
    $genreHead = New-Object System.Windows.Forms.Label
    $genreHead.Text = '保存先（works 内）'
    $genreHead.Location = New-Object System.Drawing.Point(462, 40)
    $genreHead.AutoSize = $true
    $genreHead.Font = New-Object System.Drawing.Font('Meiryo UI', 8.25)
    $genreHead.ForeColor = [System.Drawing.SystemColors]::GrayText
    $form.Controls.Add($genreHead)

    # 行ごとに本物の部品を並べる。DataGridView のセル芸はイベント頼みで壊れやすいため使わない
    $panel = New-Object System.Windows.Forms.Panel
    $panel.Location = New-Object System.Drawing.Point(15, 58)
    $panel.Size = New-Object System.Drawing.Size(782, 270)
    $panel.Anchor = 'Top, Bottom, Left, Right'
    $panel.AutoScroll = $true
    $panel.BorderStyle = 'FixedSingle'
    $panel.BackColor = [System.Drawing.SystemColors]::Window

    $preview = New-Object System.Windows.Forms.Label
    $preview.Location = New-Object System.Drawing.Point(15, 336)
    $preview.Size = New-Object System.Drawing.Size(782, 40)
    $preview.Anchor = 'Bottom, Left, Right'
    $preview.UseMnemonic = $false
    $preview.AutoEllipsis = $true
    $form.Controls.Add($preview)

    $checkBoxes = @()
    $titleBoxes = @()
    $genreBoxes = @()
    for ($i = 0; $i -lt $Items.Count; $i++) {
        $y = 8 + $i * 32

        # 既定はチェックなし。選んだものだけが動く（うっかりOKでの大移動を防ぐ）
        $cb = New-Object System.Windows.Forms.CheckBox
        $cb.Location = New-Object System.Drawing.Point(12, ($y + 2))
        $cb.Size = New-Object System.Drawing.Size(18, 18)
        $cb.Checked = $false
        $panel.Controls.Add($cb)
        $checkBoxes += $cb

        $lb = New-Object System.Windows.Forms.Label
        $lb.Text = '{0}  ({1})' -f $Items[$i].FileName, $Items[$i].DateText
        $lb.Location = New-Object System.Drawing.Point(38, ($y + 4))
        $lb.AutoSize = $false
        $lb.Size = New-Object System.Drawing.Size(222, 20)
        $lb.UseMnemonic = $false
        $lb.AutoEllipsis = $true
        $panel.Controls.Add($lb)

        $tb = New-Object System.Windows.Forms.TextBox
        $tb.Location = New-Object System.Drawing.Point(267, $y)
        $tb.Width = 172
        $tb.Text = $Items[$i].DefaultTitle
        $panel.Controls.Add($tb)
        $titleBoxes += $tb

        # 参照と手入力は同じ相対パス欄を使う。長い場合は末尾を見せる。
        $box = New-Object System.Windows.Forms.TextBox
        $box.Location = New-Object System.Drawing.Point(447, $y)
        $box.Width = 237
        $box.Anchor = 'Top, Left, Right'
        $box.Add_TextChanged({
            $this.Tag = $null
            $tips.SetToolTip($this, $this.Text)
            $preview.Text = $this.Text
        })
        $box.Add_Enter({ $preview.Text = $this.Text })
        $showEnd = {
            if ($this.IsHandleCreated -and $this.TextLength -gt 0 -and -not $this.Focused) {
                # 幅を狭めたときも末尾までスクロールし直す。
                $this.Select(0, 0)
                $this.ScrollToCaret()
                $this.Select($this.TextLength, 0)
                $this.ScrollToCaret()
            }
        }
        $box.Add_LostFocus($showEnd)
        $box.Add_SizeChanged($showEnd)
        $panel.Controls.Add($box)
        $genreBoxes += $box

        $browse = New-Object System.Windows.Forms.Button
        $browse.Text = '参照…'
        $browse.Location = New-Object System.Drawing.Point(690, ($y - 1))
        $browse.Size = New-Object System.Drawing.Size(72, 26)
        $browse.Anchor = 'Top, Right'
        $browse.Tag = $box
        $browse.Add_Enter({ $preview.Text = $this.Tag.Text })
        $browse.Add_Click({
            Select-GroupFolder -Owner $form -Box $this.Tag -WorksDir $WorksDir
        })
        $panel.Controls.Add($browse)
    }
    $form.Controls.Add($panel)

    $hintLabel = New-Object System.Windows.Forms.Label
    $hintLabel.Text = '新規は直接入力（例: 練習＼顔）'
    $hintLabel.Location = New-Object System.Drawing.Point(15, 398)
    $hintLabel.AutoSize = $false
    $hintLabel.Size = New-Object System.Drawing.Size(380, 22)
    $hintLabel.Anchor = 'Bottom, Left'
    $hintLabel.Font = New-Object System.Drawing.Font('Meiryo UI', 8.25)
    $hintLabel.ForeColor = [System.Drawing.SystemColors]::GrayText
    $form.Controls.Add($hintLabel)

    $okButton = New-Object System.Windows.Forms.Button
    $okButton.Text = 'OK'
    $okButton.Location = New-Object System.Drawing.Point(617, 397)
    $okButton.Anchor = 'Bottom, Right'
    $okButton.Size = New-Object System.Drawing.Size(85, 30)
    $okButton.DialogResult = [System.Windows.Forms.DialogResult]::OK
    $form.Controls.Add($okButton)

    $cancelButton = New-Object System.Windows.Forms.Button
    $cancelButton.Text = 'キャンセル'
    $cancelButton.Location = New-Object System.Drawing.Point(710, 397)
    $cancelButton.Anchor = 'Bottom, Right'
    $cancelButton.Size = New-Object System.Drawing.Size(87, 30)
    $cancelButton.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
    $form.Controls.Add($cancelButton)

    $form.AcceptButton = $okButton
    $form.CancelButton = $cancelButton

    $form.MinimumSize = New-Object System.Drawing.Size(765, 330)
    $area = [System.Windows.Forms.Screen]::FromControl($form).WorkingArea
    $form.Width = [Math]::Min($form.Width, $area.Width)
    $form.Height = [Math]::Min($form.Height, $area.Height)

    try {
        if ($form.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) { return $null }

        $answers = @()
        for ($i = 0; $i -lt $Items.Count; $i++) {
            $answers += [pscustomobject]@{
                Use   = $checkBoxes[$i].Checked
                Title = [string]$titleBoxes[$i].Text
                Genre = [string]$genreBoxes[$i].Text
                Picked = $null -ne $genreBoxes[$i].Tag
            }
        }
        return ,$answers
    }
    finally {
        $tips.Dispose()
        $form.Dispose()
    }
}

function Show-ConfirmDialog {
    param([string]$Message)
    $owner = New-Object System.Windows.Forms.Form
    $owner.TopMost = $true
    $result = [System.Windows.Forms.MessageBox]::Show($owner, $Message, 'atelier', 'YesNo', 'Question')
    return ($result -eq [System.Windows.Forms.DialogResult]::Yes)
}

# organize.bat はチェックした原稿をすべて移動したときだけ自動で閉じる。
# 0 は移動完了、1 はエラーやスキップ、2 は対象なし・中止。
try {
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    $ToolDir = [System.IO.Path]::GetFullPath(($ToolDir -replace '"', ''))

    # 絵の置き場を root.txt から読む
    $root = $null
    $rootFile = Join-Path $ToolDir 'root.txt'
    if (Test-Path -LiteralPath $rootFile) {
        $line = Get-Content -LiteralPath $rootFile -Encoding UTF8 -TotalCount 1
        if ($line) {
            $line = $line.Trim()
            if (Test-Path -LiteralPath $line -PathType Container) { $root = $line }
        }
    }
    if (-not $root) {
        Write-Host '先に setup.bat を実行してください。'
        exit 1
    }

    $wipDir = Join-Path $root 'wip'
    $worksDir = Join-Path $root 'works'
    if (-not (Test-Path -LiteralPath $wipDir -PathType Container)) {
        Write-Host 'wip フォルダが見つかりません。先に setup.bat を実行してください。'
        exit 1
    }

    $clips = @(Get-ChildItem -LiteralPath $wipDir -Filter *.clip -File | Sort-Object Name)
    if ($clips.Count -eq 0) {
        Write-Host '整理するものはありません。'
        Write-Host 'wip フォルダに .clip が見つかりませんでした。'
        exit 2
    }

    Write-Host "$($clips.Count) 件見つかりました。"
    $items = @()
    foreach ($clip in $clips) {
        Write-Host ('  {0}  ({1} 更新)' -f $clip.Name, $clip.LastWriteTime.ToString('yyyy-MM-dd'))
        $items += [pscustomobject]@{
            Clip         = $clip
            FileName     = $clip.Name
            DateText     = $clip.LastWriteTime.ToString('yyyy-MM-dd')
            DefaultTitle = $clip.BaseName
        }
    }

    $answers = Show-OrganizeDialog -Items $items -WorksDir $worksDir
    if ($null -eq $answers) {
        Write-Host '中止しました。何も変更していません。'
        exit 2
    }

    $plan = @()
    $plannedFiles = @{}
    $skipped = 0
    $left = 0

    for ($i = 0; $i -lt $items.Count; $i++) {
        $clip = $items[$i].Clip
        $answer = $answers[$i]

        # チェックなしは静かに見送る（既定が全行チェックなしのため、1件ずつ騒がない）
        if (-not $answer.Use) {
            $left++
            continue
        }

        # 末尾のドット・空白はフォルダ名に使えないため落とす
        $title = $answer.Title.Trim().TrimEnd('.', ' ')
        # 参照したフォルダ名にある全角記号はそのまま使い、手入力だけ区切りを読み替える。
        if ($answer.Picked) {
            $genreSegments = @($answer.Genre -split '\\')
        } else {
            $genreSegments = @(($answer.Genre -replace '[/／＼￥¥]', '\') -split '\\' |
                ForEach-Object { $_.Trim().TrimEnd('.', ' ') } | Where-Object { $_ -ne '' })
        }

        if ($title -eq '') {
            Write-Host "  スキップ: $($clip.Name)（タイトルが空です）"
            $skipped++
            continue
        }
        if ($genreSegments.Count -eq 0) {
            Write-Host "  スキップ: $($clip.Name)（グループが空です）"
            $skipped++
            continue
        }
        if ($title.IndexOfAny('\/:*?"<>|'.ToCharArray()) -ge 0) {
            Write-Host "  スキップ: $($clip.Name)（タイトルに \ / : * ? `" < > | は使えません）"
            $skipped++
            continue
        }
        if (@($genreSegments | Where-Object { $_.IndexOfAny(':*?"<>|'.ToCharArray()) -ge 0 }).Count -gt 0) {
            Write-Host "  スキップ: $($clip.Name)（グループに : * ? `" < > | は使えません）"
            $skipped++
            continue
        }
        $genre = $genreSegments -join '\'

        # 作品はフォルダを挟まず、指定されたグループに「YYYYMMDD-タイトル.clip」として直接置く
        $date = $clip.LastWriteTime
        $workName = $date.ToString('yyyyMMdd') + '-' + $title
        $relDir = "works\$genre"
        $destDir = Join-Path $root $relDir
        $destFile = Join-Path $destDir "$workName.clip"

        if (Test-Path -LiteralPath $destFile) {
            Write-Host "  スキップ: $($clip.Name)（同じ名前の作品 $workName.clip が既にあります）"
            $skipped++
            continue
        }
        if ($plannedFiles.ContainsKey($destFile)) {
            Write-Host "  スキップ: $($clip.Name)（同じ日付・タイトルのものがこの中にもうあります）"
            $skipped++
            continue
        }
        $plannedFiles[$destFile] = $true

        # 動かすのは .clip だけ。画像などの他のファイルには一切触れない
        $plan += [pscustomobject]@{
            Title   = $title
            Genre   = $genre
            DestDir = $destDir
            Source  = $clip.FullName
            DestRel = "$relDir\$workName.clip"
            Dest    = $destFile
        }
    }

    if ($plan.Count -eq 0) {
        Write-Host ''
        if ($left -eq $items.Count) {
            Write-Host 'チェックが入っていなかったので、何もしませんでした。'
        } else {
            Write-Host '移動できるものがありませんでした。'
        }
        if ($skipped -gt 0) { exit 1 }
        exit 2
    }

    # 実行計画の全文はコンソールへ、確認ダイアログには要約だけを出す
    Write-Host ''
    Write-Host '以下のように移動します。'
    foreach ($item in $plan) {
        Write-Host ''
        Write-Host "  $($item.Title)  [$($item.Genre)]"
        Write-Host "    $($item.DestRel)"
    }
    Write-Host ''

    if (-not (Show-ConfirmDialog -Message "$($plan.Count)件を移動します。実行しますか?")) {
        Write-Host '中止しました。何も変更していません。'
        exit 2
    }

    $done = 0
    $failed = 0
    foreach ($item in $plan) {
        try {
            [void][System.IO.Directory]::CreateDirectory($item.DestDir)
            [System.IO.File]::Move($item.Source, $item.Dest)
            Write-Host "  移動しました: $($item.Title)  [$($item.Genre)]"
            $done++
        }
        catch {
            # 途中で失敗しても巻き戻さない。残りの件は続行する
            Write-Host "  移動できませんでした: $($item.Title)（ファイルが開いたままになっていませんか）"
            $failed++
        }
    }

    Write-Host ''
    Write-Host "$done 件を移動しました。"
    if ($failed -gt 0) { Write-Host "$failed 件は移動できませんでした。wip に残っています。" }
    if ($skipped -gt 0) { Write-Host "$skipped 件はスキップしました。wip に残っています。" }
    if ($left -gt 0) { Write-Host "$left 件はチェックを入れなかったので、wip にそのままです。" }
    if ($failed -gt 0 -or $skipped -gt 0) { exit 1 }
    exit 0
}
catch {
    Write-Host ''
    Write-Host "エラーが発生しました: $($_.Exception.Message)"
    exit 1
}
