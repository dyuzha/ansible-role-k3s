# Molecule-сценарий `proxmox`

Тест роли на трёх настоящих VM в Proxmox VE: один `server` и два `agent` на мосту `vmbr0`, адреса через QEMU Guest Agent, SSH, установка роли, проверка идемпотентности, восстановление конфига после side effect и доказательство фактического join агентов через `kubectl get nodes`.

Разделение ответственности:

| Слой | Что делает |
|---|---|
| OpenTofu (`molecule/proxmox/tofu/`) | жизненный цикл трёх VM: clone, start, destroy |
| Molecule | тестовый жизненный цикл роли: create, prepare, converge, idempotence, side_effect, verify, cleanup, destroy |
| Ansible | содержимое VM: установка и настройка k3s |

## Топология

| Molecule instance | Группы | k3s | VM |
|---|---|---|---|
| `server` | `k3s_test`, `k3s_server` | `k3s_mode: server`, `k3s_tls_san` = свой внутренний IP | `<prefix>-server` |
| `agent-1` | `k3s_test`, `k3s_agents` | `k3s_mode: agent`, `k3s_url` = `https://<server-ip>:6443` | `<prefix>-agent-1` |
| `agent-2` | `k3s_test`, `k3s_agents` | `k3s_mode: agent`, `k3s_url` = `https://<server-ip>:6443` | `<prefix>-agent-2` |

Адрес сервера не прописан в конфигурации: `converge.yml` берёт `ansible_host` сервера из инвентаря Molecule, который заполняет `create.yml` по данным Guest Agent. Токен кластера — тестовый placeholder из `molecule.yml` (`k3s_test_token`), одинаковый на server и agent и не являющийся реальным секретом. На server он передаётся установщику при первой установке (`INSTALL_K3S_EXEC`), в `config.yaml` сервера его нет.

`prepare.yml` задаёт каждой VM hostname, равный имени instance: имя узла k3s по умолчанию совпадает с hostname, а шаблон 9002 не даёт трём клонам уникальных имён. Без этого агенты не смогли бы одновременно войти в кластер.

DNS шаблона 9002 (ISP-серверы `188.43.239.146` и `212.109.195.93`) не отвечает, поэтому `prepare.yml` переводит тестовые VM на OpenDNS из `k3s_test_dns`: ставит `systemd-resolved`, пишет `/etc/systemd/resolved.conf`, восстанавливает симлинк `/etc/resolv.conf` на стаб (cloud-init пишет файл напрямую) и задаёт резолверы на линке, потому что DHCP-DNS в `systemd-resolved` приоритетнее глобальных. Работоспособность проверяется через `getent hosts get.k3s.io` — тем же путём, которым ходит `get_url`.

## Отличия от буквы ТЗ (осознанные)

1. **Драйвер `default`, а не `delegated`.** Это один и тот же delegated-драйвер Molecule: VM создаёт OpenTofu, Molecule только подключается к готовым хостам. В molecule 26.11 плагин регистрируется под именем `default`, значение `delegated` в `driver.name` падает с `Failed to find driver delegated` (проверено на 26.11.1 в роли proxy3).
2. **`side_effect` удаляет конфиг, а не останавливает сервис.** Роль не управляет состоянием `k3s`/`k3s-agent`: их запускает установщик, а роль только перезапускает сервис при изменении конфига. Остановленный сервис повторный converge не поднял бы, поэтому side effect — удаление `/etc/rancher/k3s/config.yaml` на server: второй converge восстанавливает файл, а verify проверяет конфиг и кластер.
3. **Нет скриптов ожидания SSH и получения IP.** Логика живёт в одном месте — в `create.yml`: адреса берутся из output провайдера (`ipv4_addresses` от Guest Agent), SSH проверяется модулем `wait_for` и реальным `ssh` с нужными опциями.
4. **`community.proxmox` не добавлен.** VM создаёт OpenTofu, модули этой коллекции не используются; в `requirements.yml` сценария нет коллекций.

## Prerequisites

- `tofu` (OpenTofu) в `PATH`; проверено на 1.13.9;
- Molecule 26.11.1 и ansible-core 2.22.0: глобальный `molecule` или из виртуального окружения репозитория;
- Proxmox VE с node `pve`, пулом `Tofu-pull`, datastore `local-lvm`, мостом `vmbr0` и cloud-init шаблоном `9002` (Debian 13);
- API-токен с правами из `ansible/infra/docs/testing-plan.md` (роль `AnsibleTestVM` на `/pool/Tofu-pull`, `VM.Clone`+`VM.Audit` на `/vms/9002`);
- в шаблоне `9002` установлен и запущен `qemu-guest-agent`, `ciuser` и SSH-ключ пользователя из `sshkeys` (проверяется в `prepare.yml`);
- egress с тестовых VM к `get.k3s.io` и GitHub releases: роль скачивает установщик и бинарники k3s;
- свободные VM ID: три подряд, начиная с `vm_id_base`.

## Переменные окружения

| Переменная | Обязательна | По умолчанию | Назначение |
|---|---|---|---|
| `PROXMOX_VE_ENDPOINT` | да | — | `https://192.168.88.77:8006/` |
| `PROXMOX_VE_API_TOKEN` | да | — | `user@realm!tokenid=secret`; в вывод не попадает |
| `PROXMOX_VE_INSECURE` | нет | — | `true` для самоподписанного сертификата стенда |
| `MOLECULE_PROXMOX_SSH_USER` | нет | `dyuzha` | пользователь SSH; должен совпадать с `ciuser` шаблона |
| `MOLECULE_PROXMOX_SSH_PRIVATE_KEY` | нет | `~/.ssh/id_ed25519` | приватный ключ, соответствующий `sshkeys` шаблона |
| `MOLECULE_PROXMOX_SSH_PORT` | нет | `22` | порт SSH |
| `MOLECULE_PROXMOX_SSH_TIMEOUT` | нет | `300` | таймаут ожидания SSH, секунды |
| `MOLECULE_PROXMOX_VM_ID_BASE` | нет | `4040` | VM ID сервера; агенты получают `+1` и `+2` |
| `MOLECULE_PROXMOX_VM_NAME_PREFIX` | нет | `ansible-test-k3s` | префикс имён VM; должен начинаться с `ansible-test-` |
| `MOLECULE_PROXMOX_TOFU_BIN` | нет | `tofu` | путь к бинарю OpenTofu |

Токен и остальные значения удобно держать в локальном файле (он не в Git):

```bash
set -a; . ~/.config/ansible/pve.env; set +a
```

Секреты не пишутся в файлы репозитория, не попадают в `molecule.yml` и не выводятся: проверки токена и ключа выполняются с `no_log: true`, а вывод `tofu` печатается без значений переменных.

## Что создаётся

| Ресурс | Значение |
|---|---|
| VM ID | `vm_id_base`, `vm_id_base + 1`, `vm_id_base + 2` |
| Имена VM | `<MOLECULE_PROXMOX_VM_NAME_PREFIX>-server`, `-agent-1`, `-agent-2` |
| Tags | `molecule`, `molecule-proxmox`, `k3s`, `server`/`agent` |
| Источник | клон шаблона `9002`, node `pve`, pool `Tofu-pull` |
| Диск | `local-lvm` |
| Сеть | `vmbr0`, адрес по DHCP |
| State и план | `molecule/proxmox/tofu/` (в `.gitignore`) |

`destroy.yml` вызывает `tofu destroy` только в каталоге `molecule/proxmox/tofu` и после удаления проверяет, что в state не осталось ресурсов. Шаблон `9002`, пул `Tofu-pull`, datastore и чужие VM не затрагиваются: в конфигурации описаны только три тестовых ресурса, а `create.yml` отказывается применять план, если в нём есть что-то кроме `create` для `k3s_server`, `k3s_agent_1` и `k3s_agent_2`.

## Команды

```bash
cd roles/k3s
set -a; . ~/.config/ansible/pve.env; set +a

molecule list --scenario-name proxmox
molecule syntax --scenario-name proxmox

# Отдельные шаги (create/converge/destroy меняют реальную инфраструктуру)
molecule create      --scenario-name proxmox
molecule prepare     --scenario-name proxmox
molecule converge    --scenario-name proxmox
molecule idempotence --scenario-name proxmox
molecule side-effect --scenario-name proxmox
molecule converge    --scenario-name proxmox
molecule verify      --scenario-name proxmox
molecule destroy     --scenario-name proxmox

# Полный цикл
molecule test --scenario-name proxmox
```

Проверить изолированный план, ничего не создавая:

```bash
cd molecule/proxmox/tofu
tofu init
tofu validate
tofu plan -var=vm_id_base=4040 -var=vm_name_prefix=ansible-test-k3s-demo
```

Если прогон упал между `create` и `destroy`, VM остаются в Proxmox. Убрать их:

```bash
molecule destroy --scenario-name proxmox
```

## Как читать lifecycle

| Шаг | Что делает | Что доказывает |
|---|---|---|
| `dependency` | `ansible-galaxy collection install -r requirements.yml` | коллекции для роли на месте (сейчас пустые) |
| `cleanup` | останавливает `k3s`/`k3s-agent`, если VM доступны (`ignore_unreachable`, `failed_when: false`) | не блокирует destroy у недоступной VM |
| `destroy` | `tofu destroy` в изолированном state, проверка пустого state | прошлый прогон не оставил VM |
| `syntax` | `ansible-playbook --syntax-check` по `converge.yml` | плейбук синтаксически корректен |
| `create` | env → `tofu init/validate/plan` → проверка плана → `apply` → IPv4 от Guest Agent → instance config → SSH | три VM созданы, адреса получены от агентов, SSH работает |
| `prepare` | OS, hostname, DNS (`systemd-resolved` → OpenDNS), systemd, `qemu-guest-agent`, `curl`/`wget`, `ss`/`pgrep`/`grep` | гость соответствует ожиданиям, резолвинг работает, ошибки не маскируются |
| `converge` | server, затем agent-ы; роль из рабочей копии | роль применяется к трём узлам |
| `idempotence` | второй прогон того же `converge.yml` | `changed=0` |
| `side_effect` | удаляет `/etc/rancher/k3s/config.yaml` на server | дрейф конфига действительно создан |
| `converge` | тот же плейбук | конфиг восстановлен, сервис перезапущен обработчиком |
| `verify` | конфиги и права, сервисы, `kubectl get nodes` | три узла `Ready`, join агентов доказан |
| `cleanup` | останавливает сервисы | мягкая остановка перед удалением |
| `destroy` | `tofu destroy`, проверка пустого state | тестовых VM нет; ничего чужого не удалено |

## Проверки в `verify.yml`

- `k3s.service` на server и `k3s-agent.service` на агентах существуют, `enabled` и `running`;
- процесс `k3s` запущен на агентах;
- `/etc/rancher/k3s/config.yaml` имеет права `0644` на server (секрета в нём нет) и `0600` на агентах (там токен);
- конфиг server содержит `write-kubeconfig-mode`, `tls-san` с внутренним адресом server и `node-label`;
- конфиг агентов содержит `server: "https://<server-ip>:6443"`, `token` и `node-label` с тестовой меткой `molecule=true`;
- `k3s kubectl get nodes` показывает ровно три узла `Ready` (ожидание до пяти минут);
- имена узлов совпадают с `server`, `agent-1`, `agent-2`: это и есть доказательство join;
- внутренние адреса узлов из кластера содержат адрес server из инвентаря Molecule — кластер собран в сети `vmbr0`;
- загружены kernel-модули `overlay` и `br_netfilter`: проверка, недоступная docker-сценарию.

## Troubleshooting

| Симптом | Причина и что делать |
|---|---|
| `get.k3s.io не резолвится` | `prepare.yml` не применил OpenDNS: проверьте `/etc/systemd/resolved.conf`, симлинк `/etc/resolv.conf` и вывод `resolvectl dns`; резолверы задаются в `k3s_test_dns` (`molecule.yml`) |
| `QEMU Guest Agent не сообщил пригодный IPv4` | в шаблоне не работает `qemu-guest-agent`; `prepare.yml` проверяет это раньше, но IP нужен уже в `create` |
| `Не задана обязательная переменная окружения PROXMOX_VE_*` | не загружен `~/.config/ansible/pve.env` |
| `vm_id_base должен лежать в диапазоне 4000-4997` | выберите другой свободный диапазон из трёх ID |
| `План содержит не только создание тестовых VM` | в state появился чужой ресурс; разберитесь, не запуская apply |
| `Не удалось войти по SSH` | `ciuser` шаблона и `MOLECULE_PROXMOX_SSH_USER` различаются, либо ключа нет в `sshkeys` шаблона |
| `Кластер должен состоять из трёх узлов` | агенты не подключились: проверьте `journalctl -u k3s-agent` и доступность `6443/tcp` на server |
| `changed != 0` на `idempotence` | реальный дефект идемпотентности роли; не маскируйте его через `changed_when: false` |
