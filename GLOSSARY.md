# Desktop session

The NixOS desktop these dotfiles build: a niri session with a noctalia shell, and what covers or guards it when the user steps away.

## Language

### Stepping away

**Lock**:
The noctalia lock screen, which covers the session until the user's password is entered.
_Avoid_: Lockscreen, screen lock

**Screensaver**:
Fullscreen terminal effects drawn over an unlocked session on every output. It does not protect the session.
_Avoid_: Lock, idle screen

**Manual screensaver**:
A Screensaver the user starts on purpose. However it ends, a Lock follows.
_Avoid_: Screensaver lock

**Idle screensaver**:
A Screensaver started by inactivity. It ends without a Lock. Only the idle Lock timeout locks.
