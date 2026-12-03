# k3s — Ansible-роль

Ansible-роль устанавливает k3s официальным скриптом `get.k3s.io` и рендерит `/etc/rancher/k3s/config.yaml` для одного узла: `server` (control plane) или `agent` (worker).

[![Lint](https://github.com/dyuzha/ansible-role-k3s/actions/workflows/lint.yml/badge.svg?branch=main)](https://github.com/dyuzha/ansible-role-k3s/actions/workflows/lint.yml?query=branch%3Amain)
[![License](https://img.shields.io/github/license/dyuzha/ansible-role-k3s.svg)](LICENSE)
[![Platforms](https://img.shields.io/badge/platforms-Debian%2013-informational)](meta/main.yml)
[![pre-commit](https://img.shields.io/badge/pre--commit-enabled-brightgreen?logo=pre-commit)](.pre-commit-config.yaml)

## Возможности

- установка k3s заданной версии и апгрейд при несовпадении версии;
- режим `server` с `tls-san`, метками узла и отключением встроенных компонентов;
- режим `agent` с подключением к серверу по `k3s_url` и токеном кластера;
- идемпотентность: при совпадении установленной и заданной версии установщик не запускается;
- конфиг агента с токеном кластера — с правами `0600`, серверный конфиг без секрета — `0644`.

## Требования

- Debian 13 (trixie) — единственная ОС, на которой роль проверена molecule-сценарием;
- Ansible версии 2.10 или новее (совпадает с `min_ansible_version` в `meta/main.yml`);
- права `become: true` на целевых хостах;
- доступ к интернету на целевых хостах: установщик скачивается с `https://get.k3s.io`, бинарники — с GitHub releases;
- открытые порты: `6443/tcp` на server, `8472/udp` (flannel VXLAN) и `10250/tcp` между узлами. Роль файрволом не управляет.

## Установка

```yaml
---
roles:
  - name: dyuzha.k3s
    src: https://github.com/dyuzha/ansible-role-k3s.git
    scm: git
    version: main
```

## Использование

Server:

```yaml
- name: Configure k3s server
  hosts: k3s_servers
  become: true
  roles:
    - role: dyuzha.k3s
      k3s_mode: server
      k3s_version: v1.37.2+k3s1
      k3s_tls_san:
        - k3s.example.com
      k3s_node_labels:
        - "node-role=control-plane"
```

Agent:

```yaml
- name: Configure k3s agents
  hosts: k3s_agents
  become: true
  roles:
    - role: dyuzha.k3s
      k3s_mode: agent
      k3s_version: v1.37.2+k3s1
      k3s_url: https://10.0.0.5:6443
      k3s_token: "{{ vault_k3s_token }}"
```

Без `k3s_token` на server k3s генерирует случайный токен в `/var/lib/rancher/k3s/server/node-token`. Если токен нужен заранее (например, для агентов из другого плейбука), задайте `k3s_token` и на server: роль передаёт его установщику при первой установке, потому что k3s шифрует этим токеном bootstrap-данные кластера. Через `config.yaml` токен server задать нельзя — рестарт с другим токеном завершается ошибкой `bootstrap data already found and encrypted with different token`, поэтому сменить токен после инициализации кластера тоже нельзя.

## Переменные

| Переменная | Тип | По умолчанию | Описание |
|---|---|---:|---|
| `k3s_mode` | string | — (обязательна) | Режим узла: `server` или `agent`. |
| `k3s_version` | string | — (обязательна) | Версия k3s в формате `vX.Y.Z+k3sN`, например `v1.37.2+k3s1`. |
| `k3s_token` | string | — (секрет) | Токен кластера. Обязателен для `agent` (не короче 32 символов). Для `server` опционален и действует только при первой установке: им шифруются bootstrap-данные кластера, после инициализации токен менять нельзя. Хранится в Vault. |
| `k3s_url` | string | — (обязательна для agent) | URL API-сервера, `https://<server>:6443`. |
| `k3s_tls_san` | list | `[]` | SAN сертификата API-сервера (IP или DNS), только для `server`. |
| `k3s_node_labels` | list | `[]` | Метки узла `key=value`; рендерятся в `node-label` для обоих режимов. |
| `k3s_disable` | list | `[]` | Отключаемые компоненты server, например `traefik`, `coredns`, `servicelb`. |

Секреты в `defaults/main.yml` не задаются: отсутствие токена для `agent` останавливает роль понятным assert-сообщением.

## Теги

- `install` — проверка версии, загрузка установщика, установка или апгрейд k3s;
- `config` — каталог `/etc/rancher/k3s` и рендеринг `config.yaml`.

## Проверка

```bash
make check
```

GitHub Actions запускает `make check` на каждый push и pull request.

Molecule-сценарий `proxmox` поднимает три VM на стенде Proxmox VE (server и два agent), проверяет идемпотентность и фактическое подключение агентов через `kubectl get nodes`. Требования, переменные окружения и разбор шагов — в [molecule/proxmox/README.md](molecule/proxmox/README.md).

## Разработка

Для запуска той же проверки перед каждым коммитом:

```bash
pre-commit install
pre-commit run --all-files
```

## Ограничения

- Один server без HA: etcd и multi-server не поддерживаются.
- Роль не забирает kubeconfig с сервера и не выполняет bootstrap кластера (ArgoCD и т. п.).
- Роль не управляет файрволом: порты k3s открываются средствами стенда.
- Роль не управляет состоянием сервисов `k3s` и `k3s-agent`: их запускает и перезапускает установщик и обработчики роли.
- При смене `k3s_version` установщик запускается повторно и выполняет апгрейд; откат версии не поддерживается установщиком.
- `k3s_token` на server применяется только при первой установке; задать его на уже инициализированном кластере роль не может.

## Лицензия

Проект распространяется по лицензии MIT. Полный текст находится в файле [LICENSE](LICENSE).
