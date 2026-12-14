{...}: {
  # Widen logind's inhibitor delay window to 15s so the lock-before-sleep user
  # service can lock WlSessionLock and verify `secure == true` before suspend.
  services.logind.settings.Login = {
    InhibitDelayMaxSec = 15;
    HandleLidSwitch = "suspend";
    HandleLidSwitchExternalPower = "suspend";
    HandleLidSwitchDocked = "ignore";
    HandlePowerKey = "ignore";
  };
}
