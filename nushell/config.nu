# https://github.com/nushell/nushell/blob/main/crates/nu-config/default_files/doc_config.nu

$env.PATH = [
    /usr/local/share/dotnet
    /opt/homebrew/bin
    /opt/homebrew/opt/curl/bin
    /usr/local/bin
    /usr/bin
    /bin
    /usr/sbin
    /sbin
    ($env.HOME)/.cargo/bin
    ($env.HOME)/.dotnet/tools
    ($env.HOME)/go/bin
]

$env.CARAPACE_COLOR = 0
$env.EDITOR = 'hx'
$env.LESS = '-FRim --incsearch'
$env.LS_COLORS = 'di=34:fi=30:ex=31:ln=30'
$env.PAGER = '/opt/homebrew/bin/less'
$env.RIPGREP_CONFIG_PATH = ($env.HOME)/.config/ripgreprc
$env.VISUAL = $env.EDITOR

let col_acc = 'magenta'
let col_err = 'red'
let col_pri = 'blue'
let col_sel = $'($col_acc)_reverse'

$env.PROMPT_COMMAND = {||
    let dir = match $env.PWD {
        $pwd if $pwd == '/' => '/'
        $pwd if $pwd == $nu.home-dir => '~'
        $pwd => ($pwd | path basename)
    }
    let dur = if $ans == null or $ans.duration < 5sec { '' } else { $'(ansi yellow)(($ans.duration // 1sec) * 1sec) ' }
    let status = if $ans == null or $ans.exit_code == 0 { $col_pri } else { $col_err }
    let prod = if $env.PROD? == true { $'(ansi red) !' } else { '' }
    let venv = if 'PATH_BCK' in $env { ' *' } else { '' }
    $'(ansi $'($status)_reverse') (ansi reset)($venv)($prod)(ansi $col_pri) ($dir) ($dur)(ansi reset)'
}
$env.PROMPT_COMMAND_RIGHT = ''
$env.PROMPT_INDICATOR = $'(ansi $col_acc)>(ansi reset) '

$env.config = {
    abbreviations: {
        e: $env.EDITOR
        g: 'git'
        gi: 'gitu'
        l: 'ls'
    }
    color_config: {
        search_result: $col_sel
        shape_custom: green
        shape_directory: default
        shape_external: green
        shape_externalarg: default
        shape_filepath: default
        shape_globpattern: default
        shape_flag: default
        shape_int: default
        shape_internalcall: green
        shape_string: default
    }
    completions: {algorithm: fuzzy}
    history: {file_format: 'sqlite', isolation: true}
    show_banner: false
    show_hints: false
    table: {index_mode: 'auto', mode: 'none'}
}

let style = {
    description_text: default
    match_text: {attr: u}
    selected_match_text: {attr: ur}
    selected_text: $col_sel
    text: default
}

$env.config.menus ++= [
    {
        marker: $'(ansi $col_acc)| '
        name: completion_menu
        only_buffer_difference: false
        style: $style
        type: {layout: columnar}
    }
    {
        marker: $'(ansi $col_acc)| '
        name: ide_completion_menu
        only_buffer_difference: false
        style: $style
        type: {layout: ide}
    }
    {
        marker: $'(ansi $col_acc)? '
        name: help_menu
        only_buffer_difference: true
        style: $style
        type: {layout: description}
    }
    {
        marker: $'(ansi $col_acc)? '
        name: history_menu
        only_buffer_difference: true
        style: $style
        type: {layout: list}
    }
]

# ai
def ai-review [src: string = 'main', tgt: string = 'HEAD'] {
    let diff = 'diff.txt'
    try {
        ^git diff --histogram $'($src)...($tgt)' | save --raw $diff
        ^copilot -p $'Review the PR changes in ($diff). Search for bugs, regressions, and inconsistencies.'
    } finally {
        rm $diff
    }
}

# autocomplete
def carapace-su [] {
    mkdir $nu.user-autoload-dirs.0
    carapace _carapace nushell | save --force ($nu.user-autoload-dirs.0)/carapace.nu
}

# command
def cmd-edit [] {
    let tmp = mktemp --suffix '.nu'
    try {
        commandline | save --force --raw $tmp
        ^$env.EDITOR $tmp
        let edited = open --raw $tmp | str trim --right --char "\n"
        commandline edit --replace $edited
    } finally {
        rm $tmp
    }
}
def input-fuzzy [t: string] { input list --fuzzy --no-separator --no-footer $'(ansi $col_acc)($t)(ansi reset)' }
def cmd-last-insert [] {
    let el = (
    history
      | last
      | get command
      | split row ' '
      | input-fuzzy 'Last Command'
  )
    if $el != null { commandline edit --insert $el }
}

# docs
def typst-ls [] {
    glob '*.typ'
}
def typst-to-pptx [f: path@"typst-ls"] {
    let stem = $f | path parse | get stem
    let out = ($env.PWD)/out/($stem)
    let ppi = 512
    mkdir $out
    ^typst compile --ppi $ppi $f ($out)/page-{0p}.png
    let md = (
  glob $'($out)/*.png'
    | sort
    | each { |page|
      let name = $page | path basename
      $'# {background-image="($out)/($name)"}'
    }
    | str join "\n\n---\n\n"
)
    $md | save ($out)/main.md
    ^pandoc --dpi $ppi ($out)/main.md -o ($env.PWD)/($stem).pptx
    rm --recursive $out
}

# diagram
def d2-ls [] {
    glob '*.d2'
}
def d2-icat [f: path@"d2-ls"] {
    let img = $f | path parse | update extension png | path join
    ^d2 $f $img
    viu $img
}
def d2-icat-watch [f: path@"d2-ls"] {
    clear
    d2-icat $f

    for ev in (watch -d 1sec $f) {
        if $ev.operation == 'Create' {
            clear
            d2-icat $f
        }
    }
}
def d2-su [] {
    let queries = $env.HOME | path join .config helix runtime queries d2
    mkdir $queries
    for f in [highlights.scm injections.scm locals.scm folds.scm] {
        http get --raw $"https://raw.githubusercontent.com/ravsii/tree-sitter-d2/main/queries/($f)"
        | save --force --raw ($queries | path join $f)
    }
    ^hx --grammar fetch
    ^hx --grammar build
}

# file system
def c [f: path] { ^cat $f }
def --env cd-history [] {
    let dir = (
        history
        | get cwd
        | reverse
        | uniq
        | input-fuzzy 'Directory'
    )
    if $dir != null { cd $dir }
}
def ql [f: glob] { qlmanage -p $f }
def replace [p: string, r: string] {
    rg -l --hidden $p
    | lines
    | each { |f|
        let cnt = (open --raw $f)
        let new = $cnt | str replace -a -m -r $p $r

        print ($new | ^git diff --color=always --no-index $f - | complete).stdout
        print --no-newline $"Apply to ($f)? [y/n] "

        let key = (input listen --types [key])
        print $key.code

        match ($key.code) {
          'y' => { $new | save --force $f; print 'Applied' }
          _ => { print 'Skipped' }
        }
      }
}

# macOS
def app-ls [] {
    glob '/System/Applications/*.app' | append (glob '/Applications/*.app')
}
def app-id [app: path@"app-ls"] {
    ^mdls -name kMDItemCFBundleIdentifier $app
}
def shortcuts-open [] {
    ls *.cherri | each {|f| cherri $f.name --open; input "Press Enter to continue..." }
    rm *.shortcut
}

# packages
def pkg-su [] {
    for p in [csharpier csharprepl fantomas roslyn-language-server] {
        ^dotnet tool install --global $p
    }
}
def pkg-up [] {
    try {
        brew upgrade
        brew autoremove
        brew cleanup
        brew doctor
    }

    cargo-su

    for p in (^dotnet tool list --format json --global | from json | get data) {
        ^dotnet tool update --global --prerelease $p.packageId
    }
}

# python
def --env py-a [] {
    if 'PATH_BCK' in $env {
        error make {msg: 'venv is already active'}
    }
    let venv = $env.PWD | path join .venv bin
    if ($venv | path type) != dir {
        error make {msg: 'No venv found'}
    }
    $env.PATH_BCK = $env.PATH
    $env.PATH = ($env.PATH | prepend $venv)
    $env.PYTHONPATH = $env.PWD
}
def --env py-d [] {
    if 'PATH_BCK' not-in $env {
        error make {msg: 'No venv is active'}
    }
    $env.PATH = $env.PATH_BCK
    hide-env PATH_BCK
    hide-env PYTHONPATH
}
def --env py-su [] {
    python3 -m venv .venv
    py-a
    pip install --upgrade pip
    pip install .
}

# rust
def cargo-su [] {
    for p in [brunoroque06/feed brunoroque06/pkg nushell/nufmt] {
        ^cargo install --git $'https://github.com/($p)'
    }
}
def cargo-test-watch [f: path] {
    for ev in (watch -d 1sec -g **/*.rs $f) {
        try {
            clear
            cargo test
        }
    }
}

# terminal
def colors [] {
    [
        black
        red
        green
        yellow
        blue
        magenta
        cyan
        white
        dark_gray
        light_red
        light_green
        light_yellow
        light_blue
        light_magenta
        light_cyan
        light_gray
    ]
    | each {|c|
      let label = $c | fill --width 14
      $'(ansi { fg: $c attr: r })  (ansi reset) (ansi $c)($label)(ansi reset)'
    }
    | chunks 8
    | each {|r| $r | str join '' }
}

# version control
def git-ls [] {
    ^git ls-files | lines
}
def git-log-p [f: path@"git-ls"] { ^git log --follow -p -- $f }

$env.config.keybindings = (
    $env.config.keybindings
    | each {|b|
        match $b.name {
            help_menu => {
                name: help_menu
                modifier: alt
                keycode: char_h
                mode: [emacs]
                event: {send: menu, name: help_menu}
            }
            ide_completion_menu => {
                name: ide_completion_menu
                modifier: alt
                keycode: char_j
                mode: [emacs]
                event: {send: menu, name: ide_completion_menu}
            }
            _ => $b
        }
    }
)

$env.config.keybindings ++= [
    {
        name: cmd_edit
        modifier: alt
        keycode: char_e
        mode: [emacs]
        event: {send: executehostcommand, cmd: 'cmd-edit'}
    }
    {
        name: cmd_last
        modifier: alt
        keycode: char_.
        mode: [emacs]
        event: {send: executehostcommand, cmd: 'cmd-last-insert'}
    }
    {
        name: dir_history
        modifier: alt
        keycode: char_c
        mode: [emacs]
        event: {send: executehostcommand, cmd: 'cd-history'}
    }
]
