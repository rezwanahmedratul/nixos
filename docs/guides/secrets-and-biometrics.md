# Secrets & Biometrics (Optional)

Everything in this guide is **optional**. You can use the entire configuration without setting up `sops-nix`, a fingerprint reader, or an IR camera.

If you copied `hosts/default/variables.nix` directly, check these defaults first:
- `fingerprintEnable` / `fprintTuiEnable` default to `true` in `hosts/default/variables.nix` — set them to `false` if you don't have a fingerprint reader.
- `faceAuthEnable`, `githubAccessTokenEnable`, and `wallhavenApiKeyEnable` are disabled by default for new **Hosts** (they are only enabled on the author's `hosts/firefly/`).

---

## 1. Secrets with `sops-nix`

This repo uses `sops-nix` with `age` encryption to keep two optional secrets out of Git history:

| Variable in `variables.nix` | Secret key name | What it does |
| --- | --- | --- |
| `githubAccessTokenEnable` | `github_access_token` | Configures `nix` with a fine-grained GitHub PAT, raising API rate limits from **60 to 5,000 req/hr**. |
| `wallhavenApiKeyEnable` | `wallhaven_api_key` | Lets the **Desktop Shell** Wallhaven browser use NSFW purity and personal browsing filters. |

### Step 1: Generate an `age` key

Both `age` and `sops` are installed system-wide by `modules/core/security.nix`:

```bash
sudo mkdir -p /var/lib/sops-nix
sudo age-keygen -o /var/lib/sops-nix/key.txt
sudo chmod 600 /var/lib/sops-nix/key.txt
```

Print the **public** key (safe to put in `.sops.yaml`):

```bash
sudo age-keygen -y /var/lib/sops-nix/key.txt
```

> Never commit `/var/lib/sops-nix/key.txt` (your private key). Back it up safely.

### Step 2: Configure `.sops.yaml`

Replace the recipient key in `.sops.yaml` at the repo root with your own public `age` key:

```yaml
keys:
  - &primary age1yourpublickeyhere...
creation_rules:
  - path_regex: secrets/secrets\.yaml$
    key_groups:
      - age:
          - *primary
```

### Step 3: Create and encrypt `secrets/secrets.yaml`

```bash
mkdir -p secrets
sops secrets/secrets.yaml
```

Add the keys you want (with `SOPS_AGE_KEY_FILE=/var/lib/sops-nix/key.txt` if needed):

```yaml
github_access_token: github_pat_...
wallhaven_api_key: your_wallhaven_key
```

Stage the encrypted file in Git so the flake can see it:

```bash
git add .sops.yaml secrets/secrets.yaml
```

### Step 4: Point `sops-nix` to your file & enable the toggles

In `hosts/<your-host>/default.nix`:

```nix
{
  sops.defaultSopsFile = ../../secrets/secrets.yaml;
}
```

Then in `hosts/<your-host>/variables.nix`:

```nix
githubAccessTokenEnable = true;
wallhavenApiKeyEnable = true;
```

Rebuild:

```bash
nixcli rebuild
```

> If you do **not** want to use `sops-nix`, simply leave both `githubAccessTokenEnable = false;` and `wallhavenApiKeyEnable = false;`.

---

## 2. Fingerprint Authentication (`fprintd` + `fprint-tui`)

For laptops with a supported Linux fingerprint reader:

1. In `hosts/<your-host>/variables.nix`:

   ```nix
   fingerprintEnable = true;
   fprintTuiEnable = true;
   ```

2. Run `nixcli rebuild`.
3. Enroll your fingerprint(s):

   ```bash
   fprintd-enroll
   # or use the interactive TUI:
   fprint-tui
   ```

4. Verify it works:

   ```bash
   fprintd-verify
   ```

**How PAM is split**:
- The **Lockscreen** (`qylock-lock`) runs password and fingerprint concurrently on separate PAM stacks (`nixos-lock-password` and `nixos-lock-fingerprint`), so typing your password never gets blocked waiting for the sensor.
- `sudo` and `polkit-1` accept fingerprint auth.
- TTY `login` and the **Login Screen** stay password-only by default.
- After suspend/resume, `fprintd.service` is automatically restarted to recover wedged USB fingerprint readers.

---

## 3. Facial Authentication (Howdy IR Camera)

For laptops with an infrared (IR) camera supported by Linux/V4L2:

1. Find a **stable** device path for your IR camera (prefer `/dev/v4l/by-path/...` over `/dev/video2`, which can change across boots):

   ```bash
   ls -l /dev/v4l/by-path/
   ```

2. In `hosts/<your-host>/variables.nix`:

   ```nix
   faceAuthEnable = true;
   faceAuthDevicePath = "/dev/v4l/by-path/your-ir-camera-index0";
   faceAuthSudoPolkitEnable = true; # set false to restrict Howdy to Lockscreen only
   ```

3. Run `nixcli rebuild`.
4. Enroll your face:

   ```bash
   sudo howdy add
   ```

5. Test detection:

   ```bash
   sudo howdy test
   ```

**Safety defaults**:
- Howdy is configured as `sufficient` (never mandatory 2FA), so your password (and fingerprint, if enabled) always work as fallbacks.
- `abort_if_lid_closed = true` and `abort_if_ssh = true` are enabled.
- When both Howdy and fingerprint are enabled on `sudo`/`polkit-1`, Howdy runs before `fprintd` sequentially.
- On the **Lockscreen** (`qylock-lock`), `nixos-lock-face` runs on its own split PAM stack.
