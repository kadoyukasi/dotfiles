# uv tools can use UV_TOOL_BIN_DIR or XDG paths.
$UvToolsBin = Join-Path $HOME ".local/bin"
if (Get-Command uv -ErrorAction SilentlyContinue) {
    $ResolvedUvBin = & uv tool dir --bin
    if ($LASTEXITCODE -eq 0 -and $ResolvedUvBin) {
        $UvToolsBin = $ResolvedUvBin
    }
}
if ((Test-Path -LiteralPath $UvToolsBin -PathType Container) -and
    ($env:PATH -split [IO.Path]::PathSeparator) -notcontains $UvToolsBin) {
    $env:PATH = "$UvToolsBin$([IO.Path]::PathSeparator)$env:PATH"
}

if (Get-Command mise -ErrorAction SilentlyContinue) {
    $MiseActivation = & mise activate pwsh | Out-String
    if ($LASTEXITCODE -eq 0 -and $MiseActivation.Trim()) {
        Invoke-Expression $MiseActivation
    }
}

# Keep tool discovery available to automation without initializing a terminal UI.
$UseTerminalUI = $Host.UI.SupportsVirtualTerminal -and $env:TERM -ne 'dumb' -and
    -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected -and
    -not ([Environment]::GetCommandLineArgs() -match '^-(?:NonI(?:nteractive)?|Command|c|File|f|EncodedCommand|ec)$')
if ($UseTerminalUI -and (Import-Module PSReadLine -PassThru -ErrorAction SilentlyContinue)) {
    Set-PSReadLineOption -EditMode Emacs
    Set-PSReadLineOption -PredictionSource History
    Set-PSReadLineOption -PredictionViewStyle InlineView
    Set-PSReadLineOption -Colors @{
        Command   = 'Cyan'
        Parameter = 'DarkCyan'
        String    = 'Yellow'
        Operator  = 'DarkYellow'
        Variable  = 'Green'
        Number    = 'DarkGreen'
        Comment   = 'DarkGray'
        Error     = 'Red'
    }

    # Ctrl+P/N: history substring search (mirrors zsh-history-substring-search)
    Set-PSReadLineKeyHandler -Key Ctrl+p -Function HistorySearchBackward
    Set-PSReadLineKeyHandler -Key Ctrl+n -Function HistorySearchForward
    # Ctrl+V: paste from clipboard (Emacs mode binds Ctrl+V to QuotedInsert by default)
    Set-PSReadLineKeyHandler -Key Ctrl+v -Function Paste
    # F9: menu completion (Ctrl+Space removed — conflicts with Japanese IME switching)
    Remove-PSReadLineKeyHandler -Key Ctrl+Spacebar -ErrorAction SilentlyContinue
    Set-PSReadLineKeyHandler -Key F9 -Function MenuComplete
}

# eza: modern ls/tree replacement (mirrors eza on macOS)
if (Get-Command eza -ErrorAction SilentlyContinue) {
    Remove-Alias -Name ls -ErrorAction SilentlyContinue
    function ls { eza $args }
    function ll { eza -l $args }
    function la { eza -la $args }
    function lt { eza --tree $args }
}

# zoxide: smart cd with frecency history (mirrors autojump + enhancd on macOS)
if ($UseTerminalUI -and (Get-Command zoxide -ErrorAction SilentlyContinue)) {
    Invoke-Expression (& { (zoxide init powershell | Out-String) })
}

# starship: cross-platform prompt (mirrors pure prompt on macOS)
if (-not $env:STARSHIP_CONFIG) {
    $ConfigDir = if ($env:XDG_CONFIG_HOME) { $env:XDG_CONFIG_HOME } else { Join-Path $HOME ".config" }
    $CandidateConfig = Join-Path $ConfigDir "starship.toml"
    if (-not (Test-Path -LiteralPath $CandidateConfig -PathType Leaf)) {
        # The PowerShell profile may be installed even when the Starship link is absent.
        $ProfileFile = Get-Item -LiteralPath $PSCommandPath
        $ProfileSource = $ProfileFile.FullName
        if ($ProfileFile.LinkType -eq "SymbolicLink" -and $ProfileFile.Target) {
            $ProfileSource = [IO.Path]::GetFullPath([string]$ProfileFile.Target, $ProfileFile.DirectoryName)
        }
        $CandidateConfig = Join-Path (Split-Path -Parent $ProfileSource) ".config/starship.toml"
    }
    if (Test-Path -LiteralPath $CandidateConfig -PathType Leaf) {
        $env:STARSHIP_CONFIG = $CandidateConfig
    }
}
if ($UseTerminalUI -and (Get-Command starship -ErrorAction SilentlyContinue)) {
    Invoke-Expression (&starship init powershell)
}

# git VS Code integration: mirrors git-vscode-show / git-vscode-diff in .zsh/alias/git.zsh
# These are also available as `git sh` / `git di` via git aliases in .gitconfig
function git-vscode-show {
    $tmp = Join-Path $env:TEMP "git-show-$PID.patch"
    git show @args > $tmp
    code $tmp
}

function git-vscode-diff {
    $tmp = Join-Path $env:TEMP "git-diff-$PID.patch"
    git diff @args > $tmp
    code $tmp
}
