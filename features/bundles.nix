# Groups that machines usually take together.
{ config, ... }:
let inherit (config) features; in {
  # Jordan's terminal environment. Every machine with a home directory.
  features.terminal.includes = with features; [ legacy-user-apps shell agents ];

  # A graphical Linux machine the whole family can log in to.
  features.workstation.includes = with features; [
    base emacs-daemon linux-desktop jordangarrison family terminal
  ];

  # Desktop tools for working with agents.
  features.agent-desktop.includes = with features; [ herdr plannotator t3code grok-bot ];

  # FloSports integrations. Only for machines allowed to reach work.
  features.flosports.includes = with features; [ work pup ];
}
