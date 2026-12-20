# Copyright © 2026 Advanced Micro Devices, Inc.

set_param messaging.defaultLimit 10000000
namespace eval ::vivado_ai {
  variable webserver_flags {-key none}
  variable token [expr {[info exists ::env(VAI_EVENT_TOKEN)] ? $::env(VAI_EVENT_TOKEN) : "-"}]
  proc emit {event args} {
    variable token
    puts [join [list VAI_EVENT $event $token {*}$args]]
    flush stdout
  }
  proc gui_up {} { expr {![catch {set ::rdi::mode} m] && $m eq "gui"} }
  proc is_help {cmd} { expr {[lsearch -exact [lrange $cmd 1 end] -help] >= 0} }
  proc before_start_gui {cmd op} {
    if {[is_help $cmd] || [gui_up]} { return }
    variable webserver_flags
    catch {webserver -start {*}$webserver_flags}
    emit start_gui
  }
  proc after_start_gui {cmd code result op} {
    if {$code != 0 && ![is_help $cmd] && ![gui_up]} { emit stop_gui code=$code }
  }
  variable stop_from_gui 0
  proc before_stop_gui {cmd op} { variable stop_from_gui [gui_up] }
  proc after_stop_gui {cmd code result op} {
    variable stop_from_gui
    if {$stop_from_gui && ![is_help $cmd] && ![gui_up]} { emit stop_gui code=$code }
  }
}
trace add execution start_gui enter ::vivado_ai::before_start_gui
trace add execution start_gui leave ::vivado_ai::after_start_gui
trace add execution stop_gui enter ::vivado_ai::before_stop_gui
trace add execution stop_gui leave ::vivado_ai::after_stop_gui
::vivado_ai::emit ready
