# by Myasnikov VPN

Скрипт развёртывания личного WireGuard-сервера на Ubuntu/Debian: поднимает интерфейс, включает NAT, ставит SOCKS5-слой, служебный probe и systemd-юниты. Одна команда — готовый сервер.

**Стек:** Bash · WireGuard · iptables · systemd · 3proxy · Python (probe)

---

## Что настраивается

- WireGuard на UDP 51820, подсеть `10.8.0.0/24`, NAT через внешний интерфейс.
- SOCKS5-прокси 3proxy, доступный только из туннеля (`10.8.0.1:28059`).
- HTTP-probe на порту 8080: `/ping` и `/blob` на 2 МБ для проверки канала.
- Systemd-юниты с автозапуском и перезапуском.
- Правила iptables, закрывающие SOCKS5 снаружи.

## Состав

```
Myasnikov-vpn.sh        развёртывание сервера
configs/example.conf    шаблон клиентского конфига
logo.png                логотип
Снять блокировку.bat    снятие метки «скачано из интернета» на Windows
```

## Запуск

```bash
sudo bash Myasnikov-vpn.sh
```

Скрипт выведет порты и количество устройств. Клиентский конфиг импортируется в WireGuard на телефоне или компьютере.

## Фрагмент развёртывания

```bash
NIC=$(ip -4 route ls default | awk '{print $5; exit}')
mkdir -p /etc/wireguard && chmod 700 /etc/wireguard
cat > /etc/wireguard/wg0.conf <<WGEOF
[Interface]
Address = 10.8.0.1/24
ListenPort = 51820
PrivateKey = <SERVER_PRIVATE_KEY>
PostUp = sysctl -w net.ipv4.ip_forward=1; iptables -t nat -A POSTROUTING -o ${NIC} -j MASQUERADE
PostDown = iptables -t nat -D POSTROUTING -o ${NIC} -j MASQUERADE
[Peer]
PublicKey = <CLIENT_PUBLIC_KEY>
PresharedKey = <PRESHARED_KEY>
AllowedIPs = 10.8.0.2/32
WGEOF
```

## Ключи

В репозитории лежат **примеры** ключей, сгенерированные для шаблона. Перед реальным запуском замените их и создайте свои:

```bash
wg genkey | tee private.key | wg pubkey > public.key
```

Клиентские `.conf` с настоящими ключами в репозиторий не попадают — они исключены через `.gitignore`.

## Ограничения

- Скрипт рассчитан на чистый VPS с Ubuntu 22.04+/Debian 12 и root-доступом.
- Windows-обёртка приложения в репозиторий не входит: здесь только серверная часть и шаблоны.
- SOCKS5 слушает адрес туннеля и закрыт снаружи правилами iptables.
