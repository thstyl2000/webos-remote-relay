# webos-remote-relay

Two small apps that send the Magic Remote of an LG TV to another device in your network, for example to a media box on one of the TV's HDMI inputs. They run on webOS TVs in LG's developer mode; the TV is not rooted. LG provides developer mode for testing apps, not for running them permanently.

- `layer` lies invisibly over the picture. While it is switched on, it takes every key, the wheel and the pointer and sends them on. This is quicker than infrared and HDMI-CEC, which also know nothing of the pointer. It needs webOS 5 or later.
- `redkey` has no window and reports only the red key, whatever the TV shows. The app in front gets the key as well.

Both need a receiver in the network, which starts them and gets what they send. This repository does not contain one; the next section says what it has to do.

This project is not affiliated with or endorsed by LG Electronics.

## The receiver

The receiver starts an app through the TV's control API (SSAP, the one that phone apps use) with the permission `LAUNCH`. The TV asks once whether to allow the connection.

```
ssap://system.launcher/launch
{"id": "spiti.app.kodiremote", "params": {"address": "192.0.2.10", "port": 9779, "path": "/k7Jw"}}
```

`spiti.app.kodiremote` is the layer, `spiti.app.redkey` the other app. The app then connects to `address` (IPv4) and `port` and names the `path`, which begins with `/` and otherwise contains only ASCII letters, digits, `-` and `_`. A new random one for each start lets the receiver recognize the app it has started. The connection is not encrypted, so use it only in a network you trust.

### layer

The layer connects as a WebSocket (`ws://address:port/path`).

The receiver sends `on` or `off`: at once when the layer connects and when the state changes, and again at least every 5 seconds. With `on` the layer takes the remote, and nothing else on the TV gets it. With `off` the remote belongs to whatever lies below. When the layer hears nothing for 6 seconds or the connection ends, it closes.

A key or button that is still held at `off` or when the connection ends is not reported as released. The receiver has to release it by itself.

The layer sends JSON objects:

| Message | Meaning |
|---|---|
| `{"key": 37, "down": true}` | A key is pressed, or released (`false`), with [LG's key codes](https://webostv.developer.lge.com/develop/guides/magic-remote). A held key is reported once. |
| `{"wheel": 1}` | The wheel moves one step up, or down (`-1`). |
| `{"x": 960, "y": 540}` | The pointer moves, on a screen of 1920 × 1080. |
| `{"x": 960, "y": 540, "button": 0, "down": true}` | OK is pressed while the pointer is visible, or released (`false`). |
| `{"cursor": true}` | The pointer appears, or disappears (`false`). Also sent on connecting and while the layer is off. |
| `{}` | The answer to every `on` and `off`, after the layer has applied it. |

Switch the layer off instead of closing it when the TV shows something else: the TV gives a newly started app no keys for its first 8 seconds. The receiver can learn what the TV shows by subscribing to `ssap://com.webos.applicationManager/getForegroundAppInfo` (permission `READ_RUNNING_APPS`).

### redkey

This app opens a plain TCP connection and sends `GET <path>` and an empty line, both ending in CR LF. After that it sends lines ending in LF: `alive` every 3 seconds, and `red` each time the red key is pressed. The app ends with the connection.

It reads the input device of the remote (`LGE M-RCU` in `/proc/bus/input/devices`), which developer mode opens to native apps, and ignores all other keys. When the TV does not list this device, the app closes the connection right after the empty line; the receiver can start it again later.

## Installation

1. Switch on developer mode on the TV with LG's app ["Developer Mode"](https://webostv.developer.lge.com/develop/getting-started/developer-mode-app), and in that app also "Key Server".
2. Fetch the TV's SSH key. The app shows its passphrase.

   ```
   curl -o ~/.ssh/tv_webos http://<address of the TV>:9991/webos_rsa
   chmod 600 ~/.ssh/tv_webos
   ssh-add ~/.ssh/tv_webos
   ```

3. Add the TV to `~/.ssh/config`:

   ```
   Host tv
       HostName <address of the TV>
       User prisoner
       Port 9922
       IdentityFile ~/.ssh/tv_webos
       HostkeyAlgorithms +ssh-rsa
       PubkeyAcceptedAlgorithms +ssh-rsa
   ```

4. Run `./install.sh`. It needs Node.js 20 or later, because LG's packaging tool comes from npm.

Developer mode ends after a limited time unless you extend it in its app, and the TV then deletes the apps.

Tested on an LG 55NANO869PA with webOS 6.
