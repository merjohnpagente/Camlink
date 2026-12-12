# Optional: self-hosted TURN (coturn) for internet streaming

On the same Wi-Fi, WebRTC connects directly using STUN. When the camera and viewer are on **different networks** (mobile data, strict NAT, corporate Wi-Fi) a TURN relay is often needed. CamLink supports your own [coturn](https://github.com/coturn/coturn) server; nothing paid is required.

## 1. Run coturn

You need a machine with a public IP (a small VPS) and open ports:

- `3478` TCP + UDP (TURN)
- `49152–65535` UDP (relay range; narrow it in the config if you like)

```bash
cd deploy/coturn
cp turnserver.conf turnserver.local.conf
# edit: external-ip, realm, user, (and a strong password)
docker compose up -d
```

Files: [`deploy/coturn/turnserver.conf`](../deploy/coturn/turnserver.conf), [`deploy/coturn/docker-compose.yml`](../deploy/coturn/docker-compose.yml).

## 2. Point CamLink at it

On **both** phones: **Settings → Streaming preferences → Network**

| Field | Example |
|---|---|
| STUN server | `stun:stun.l.google.com:19302` (default) |
| TURN server | `turn:YOUR_SERVER_IP:3478` |
| TURN username | `camlink` |
| TURN password | the password from `turnserver.conf` |

Save. New connections use it. In the live view, **Connection → Route** shows **Relayed (TURN)** when the relay is in use, otherwise **Direct**.

## Security notes

- Use a strong password and consider TURN REST/time-limited credentials (`use-auth-secret`) for larger deployments.
- Add TLS (`turns:` on 5349) with a real certificate if you expose it long-term.
- coturn only relays encrypted WebRTC (DTLS-SRTP) media; it cannot read your video.
- Credentials entered in Settings are stored locally on the phone.
