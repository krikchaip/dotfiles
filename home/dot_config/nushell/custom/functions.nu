# list directory contents in tree view
def l [dir?: path] {
  eza --icons --hyperlink --group-directories-first --sort Name -a -T -L 1 ($dir | default ".")
}

# list directory contents in detail view
def ll [dir?: path] {
  eza --icons --hyperlink --group-directories-first --sort Name -a -lh --smart-group --time-style=relative --git --git-repos ($dir | default ".")
}

# use when "Activity Monitor" starts acting weird
def "restart activity-monitor" []: nothing -> nothing {
  rm ~/Library/Preferences/com.apple.ActivityMonitor.plist
}

# restart touchbar processes
def "restart touchbar" []: nothing -> nothing {
  sudo pkill TouchBarServer
  sudo killall ControlStrip
}

# install/reinstall system packages
def "packages install" []: nothing -> nothing {
  open ~/.local/share/chezmoi/home/.chezmoiscripts/run_onchange_install-packages.sh.tmpl
    | chezmoi execute-template
    | bash
}

# identify which values your current configuration has changed from the defaults
# ref: https://www.nushell.sh/blog/2024-12-04-configuration_preview.html#finding-overridden-values
def "nu-config diff" [] {
  let defaults = nu -n -c "$env.config = {}; $env.config | reject color_config keybindings menus | to nuon" | from nuon | transpose key default
  let current = $env.config | reject color_config keybindings menus | transpose key current

  $current | merge $defaults | where $it.current != $it.default
}

# apply system settings immediately without restarting the computer
def "system-settings apply" []: nothing -> nothing {
  osascript -e 'tell application "System Preferences" to quit'
  /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u
}

# see the differences of the current system settings, before and after modification
def "system-settings diff" []: nothing -> nothing {
  let files = [/tmp/system-settings.before, /tmp/system-settings.after]

  if ($files | path exists | any { |el| not $el }) {
    return
  }

  code --diff -n ...$files
}

# start comparing system settings. go modify the settings, then run `continue`
def "system-settings diff start" []: nothing -> nothing {
  let files = [/tmp/system-settings.before, /tmp/system-settings.after]
  let content = (defaults read | to text)

  $files | each { |f| rm -f $f; $content | save -f $f }

  return
}

# run this on subsequent changes of the system settings
def "system-settings diff continue" []: nothing -> nothing {
  let files = [/tmp/system-settings.before, /tmp/system-settings.after]

  if ($files | path exists | any { |el| not $el }) {
    system-settings diff start
    print "Some cache files are missing, modify the settings and then run this again!"

    return
  }

  mv $files.1 $files.0
  defaults read | save -f $files.1
}

# remove all nvim artifacts. restore nvim to its original state
def "restore-factory nvim" [app_name: string = "nvim"]: nothing -> nothing {
  let artifact_paths = [
    ~/.cache/
    ~/.config/
    ~/.local/share/
    ~/.local/state/
  ]

  # fix `rm` not working with relative path
  # ref: https://github.com/nushell/nushell/issues/11061#issuecomment-1812749880
  for p in $artifact_paths {
    let absolute_path =  ($p | path join $app_name | path expand)

    rm -rf $absolute_path
    print $"\(removed\) ($absolute_path)"
  }
}

# show all the work done from 10am till now
def "show work-done today" []: nothing -> nothing {
  git log --stat --relative-date --since=10am --author=(git config --get user.name)
}

# fuzzily search command aliases using fzf
def "fuzzy aliases" [...query: string]: nothing -> any {
  help aliases
    | to tsv --columns=[name expansion]
    | (fzf --header-lines=1
           --delimiter="\t+"
           --query=$"($query | str join ' ')"
           --bind=$"enter:become[($env.FZF_SHELL) {1}]"
           --bind=$"double-click:become[($env.FZF_SHELL) {1}]")
}

# interactively list items inside the current directory using fzf
def "fuzzy ls" []: nothing -> any {
  let fd = ($env.FZF_CTRL_T_COMMAND | append "--exact-depth=1" | str join " ")
  nu -c $"($fd) | fzf ($env.FZF_CTRL_T_OPTS)" | fzf-join
}

# saves the image from the clipboard to a temporary PNG file in /tmp/pngpaste
def "image save-temp" []: [
  nothing -> string
  nothing -> nothing
] {
  ^mkdir -p /tmp/pngpaste

  let $filename = date now | format date '%Y%m%d-%H%M%S' | $'/tmp/pngpaste/($in).png'
  let $data = zsh -c 'pngpaste - 2>/dev/null'

  if ($data | length) == 0 { return }
  $data | save $filename

  return $filename
}

# paste image content from the clipboard into the current tmux pane
# ref: https://stackoverflow.com/questions/35509163/insert-the-output-of-a-shell-command-directly-into-a-tmux-pane
def "image paste-tmux" [--md]: nothing -> nothing {
  try {
    let path = image save-temp
    if ($path | is-empty) { return }

    let output = if $md { $"![]\(($path)\)" } else { $path }
    $output | tmux load-buffer -b pngpaste -

    tmux paste-buffer -b pngpaste -d
  }
}

# override all modified files (MM) in chezmoi to source state
def "chezmoi override" [] {
  let mms = (chezmoi status | lines | parse "MM {path}" | get path)

  if ($mms | is-empty) {
    print "No MM files. Clean."
    return
  }

  cd ~
  $mms | each { |f| print $"override: ($f)" }
  chezmoi re-add ...$mms
}

# agent-browser wrapper that wraps the cli with zsh (it doesn't suppport nushell at the moment)
def --wrapped agent-browser [...rest] {
  zsh -c $"agent-browser ( $rest | each { |it| $it | to json } | str join ' ' )"
}

# list herdr/tmux panes that have a nushell waiting at its prompt, except the current pane.
# `session` is the server: a herdr session or a tmux socket name.
# `pane` is the id to send keys to. `label` is the readable path to the pane:
# `workspace > tab > pane` in herdr, `session > window > pane` in tmux
def "nu-panes idle" []: nothing -> table<mux: string, session: string, pane: string, label: string, cwd: string> {
  let herdr_panes = if (which herdr | is-empty) { [] } else {
    ^herdr session list --json | from json | get sessions | where running | each { |session|
      let current = if $session.socket_path == $env.HERDR_SOCKET_PATH? { $env.HERDR_PANE_ID? }
      let workspaces = ^herdr --session $session.name workspace list | from json | get result.workspaces
      let tabs = ^herdr --session $session.name tab list | from json | get result.tabs

      ^herdr --session $session.name pane list | from json | get result.panes
        | where pane_id != $current
        | where { |pane|
            let procs = ^herdr --session $session.name pane process-info --pane $pane.pane_id | complete
              | get stdout | from json | get -o result.process_info.foreground_processes | default []

            # only an interactive nushell: `nu script.nu` and `nu -c ...` do not read the prompt
            ($procs | length) == 1 and $procs.0.name == "nu" and ($procs.0.argv | skip 1 | all { $in starts-with "-" })
          }
        | each { |pane|
            let label = [
              ($workspaces | where workspace_id == $pane.workspace_id | get -o 0.label | default $pane.workspace_id)
              ($tabs | where tab_id == $pane.tab_id | get -o 0.label | default $pane.tab_id)
              ($pane.label? | default $pane.pane_id)
            ] | str join " > "

            { mux: herdr, session: $session.name, pane: $pane.pane_id, label: $label, cwd: $pane.cwd }
          }
    } | flatten
  }

  let tmux_panes = if (which tmux | is-empty) { [] } else {
    # one socket is one tmux server. the same pane id can exist on two servers
    let socket_dir = [($env.TMUX_TMPDIR? | default "/tmp") $"tmux-(^id -u)"] | path join | path expand
    let sockets = if ($socket_dir | path exists) { ls $socket_dir | where type == socket | get name } else { [] }
    let current_socket = $env.TMUX? | default "" | split row "," | first | path expand

    $sockets | each { |socket|
      let current = if $socket == $current_socket { $env.TMUX_PANE? }

      # exit code is not 0 when the server of this socket is dead
      ^tmux -S $socket list-panes -a -F "#{pane_id}\t#{pane_current_command}\t#{pane_in_mode}\t#{pane_current_path}\t#{session_name} > #{window_name} > #{pane_index}" | complete
        | get stdout | from tsv --noheaders | rename pane command in_mode cwd label
        | where command == "nu" and in_mode == 0 and pane != $current
        | each { |it| { mux: tmux, session: ($socket | path basename), pane: $it.pane, label: $it.label, cwd: $it.cwd } }
    } | flatten
  }

  $herdr_panes ++ $tmux_panes
}

# like `r`, but also restart every idle nushell in herdr and tmux
def rr []: nothing -> nothing {
  # ctrl+c first: it discards a half-typed command so `exec nu` does not append to it
  let targets = nu-panes idle

  for target in $targets {
    match $target.mux {
      "herdr" => {
        ^herdr --session $target.session pane send-keys $target.pane ctrl+c | ignore
        ^herdr --session $target.session pane run $target.pane "exec nu" | ignore
      }
      "tmux" => {
        ^tmux -L $target.session send-keys -t $target.pane C-c
        ^tmux -L $target.session send-keys -t $target.pane "exec nu" Enter
      }
    }
  }

  # `exec nu` replaces this shell without a trace, so report the other shells first
  if ($targets | is-empty) {
    print "rr: no other idle nushell found, restarted this one only"
  } else {
    print (
      $targets
        | update pane { |it| $it.label }
        | update cwd { str replace $nu.home-dir "~" }
        | reject label
        | table --index false
    )
    print $"rr: restarted this nushell and ($targets | length) more"
  }

  exec nu
}
