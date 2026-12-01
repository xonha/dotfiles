# Lab — ambiente Arch de desenvolvimento no Bazzite

O `bazzite` executa uma única máquina rootless Podman chamada `lab`, baseada
em Arch Linux. Ela usa Bash com Starship e recebe o mesmo catálogo de pacotes
de desenvolvimento definido no repositório.

| Instância | Finalidade | SSH | Workspace | Home persistente |
|---|---|---|---|---|
| `lab` | Desenvolvimento | `2224` | `~/lab/workspace` | volume `lab-home` |

A imagem é construída de `bazzite/lab/Dockerfile`. O workspace é uma pasta
normal no Bazzite e o home persistente fica no volume `lab-home`. Na primeira
inicialização, o container clona `https://github.com/xonha/dotfiles.git` em
`~/dotfiles` e executa `bash setup/apply_mise_dotfiles.sh --backup-conflicts --yes` a partir desse clone.

## Instalação e atualização

Para orquestrar a instalação a partir de um cliente com SSH, use
`./bazzite/setup.sh lab` na raiz deste repositório. Esse fluxo envia os arquivos
temporariamente, instala o Quadlet e constrói a imagem no Bazzite; o host não
precisa de mise nem de um clone persistente dos dotfiles. O clone descrito
abaixo é criado dentro do container `lab`.

Se o repositório já estiver no Bazzite, o instalador local também pode ser
executado diretamente:

```bash
cd ~/Dotfiles
./bazzite/lab/setup.sh
```

O instalador cria `~/lab/workspace`, constrói a imagem, recarrega a unidade
Quadlet `lab` e habilita linger para iniciar o serviço no boot.

## Definition of Done da reprodução

Uma recriação de `lab` só está concluída quando:

- `lab.service` está ativo e `ssh lab` funciona;
- `~/dotfiles` existe dentro do `lab` e é um clone limpo do repositório;
- `bash setup/apply_mise_dotfiles.sh --backup-conflicts --yes` foi executado a partir de `~/dotfiles`;
- o login usa Bash;
- `config/bash.conf`, `bash_profile`, `config/tmux.conf` e `config/starship.toml` estão
  presentes no home do usuário;
- `starship` e `tmux` estão disponíveis;
- `node -v` responde numa sessão interativa com o Node do mise (ver abaixo);
- `blesh` está instalado pelo AUR (com build upstream como fallback) e uma
  sessão Bash interativa expõe `BLE_VERSION`;
- `rtk` resolve para `/usr/local/bin/rtk` (mise) e `~/.claude/settings.json`
  contém o hook `rtk hook claude`;
- os checksums das configurações aplicadas foram comparados com o repositório.

O Foot fica fora do container: é uma configuração gráfica do host que abre a
conexão SSH. Portanto, sua validação ocorre no Omarchy/Bazzite host, não dentro
do `lab`.

## Node

O Node vem do mise, não do nvm. O estágio `setup/pkg_server.sh` declara a
versão em `/etc/mise/config.toml` e instala em `/usr/local/share/mise` durante
o build da imagem, fora do volume `lab-home`; assim, cada rebuild atualiza o
Node mesmo com o home persistente. O `config/bash.conf` ativa o mise nas
sessões interativas, e `NPM_CONFIG_PREFIX` faz `npm install -g` instalar em
`~/.local`. Um `~/.config/mise/config.toml` do usuário tem precedência sobre a
versão do sistema. Instalações antigas do nvm em `~/.nvm` ficam no volume e
podem ser apagadas manualmente.

## RTK

O `rtk` também vem do mise do sistema: `setup/pkg_server.sh` grava
`tools.rtk` em `/etc/mise/config.toml` e cria `/usr/local/bin/rtk` apontando
para o shim do mise, para que o hook `rtk hook claude` funcione mesmo em shells
não interativos. Como `~/.claude` mora no volume `lab-home`, o `/start.sh`
executa `setup/rtk.sh` a cada inicialização para (re)instalar o hook global do
Claude Code, do Codex e do OpenCode; o comando é idempotente e uma falha não
impede o SSH de subir.

Validação:

```bash
command -v rtk                       # /usr/local/bin/rtk
grep -n 'rtk hook claude' ~/.claude/settings.json
rtk gain
```

## Acesso

```bash
ssh lab
podman exec -it -u henrique lab bash
```

O alias SSH encaminha a porta local `3000` para a porta `3000` dentro do
ambiente.

## Podman dentro do `lab`

O `lab` roda seu próprio Podman rootless, isolado dos serviços do Bazzite.
O `docker` é o shim do `podman-docker` e o `docker-compose` é o provider do
`podman compose` (`config/containers/compose.conf`).

- `lab.container` repassa `/dev/fuse` e `/dev/net/tun`, desativa o label
  SELinux e usa `Unmask=ALL` para que os containers internos montem `/proc`.
  `SeccompProfile=unconfined` permite o `sethostname` que o `crun` executa
  em cada container interno; sem ele, `podman run` falha com
  `crun: sethostname: Operation not permitted`.
- O Dockerfile delega ao usuário os IDs `1-999` e `1001-65535` em
  `/etc/subuid`/`/etc/subgid`, os únicos mapeados pelo `keep-id` externo.
- `containers.conf` (em `/etc/containers/containers.conf.d/10-lab.conf`) usa
  `cgroupfs` e eventos em arquivo, pois não há systemd. Sem cgroups delegados,
  limites de CPU/memória por container interno não são aplicados.
- O `/start.sh` cria `/run/user/1000` e sobe `podman system service`, e o
  `config/bash.conf` exporta `XDG_RUNTIME_DIR` e `DOCKER_HOST` nas sessões SSH.

Validação:

```bash
podman info --format '{{.Host.Security.Rootless}} {{.Store.GraphDriverName}}'
podman run --rm docker.io/library/alpine echo ok
docker compose version
echo "$DOCKER_HOST"
```

Portas publicadas pelos containers internos ficam na rede do `lab`; acesse
pelo encaminhamento SSH (por exemplo, a porta `3000`).

## Gerenciamento

```bash
systemctl --user status lab.service
systemctl --user restart lab.service
journalctl --user -u lab.service -f
```

O container executa o `sshd` em foreground e possui um healthcheck que valida
o banner SSH a cada 30 segundos. Se o daemon travar depois de abrir a porta,
após 10 falhas seguidas (cerca de 5 minutos) o healthcheck marca o container
como unhealthy, o Podman o encerra e o `lab.service` o reinicia
automaticamente. Com 3 falhas, um build pesado no mesmo host chegou a derrubar
um Lab que funcionava; por isso o `setup.sh` também constrói a imagem com
`nice -n 19 ionice -c 3`, cedendo CPU e disco ao Lab e aos demais serviços.

Para recriar completamente a máquina, pare a unidade, remova o container e o
volume `lab-home`, e execute novamente `./bazzite/lab/setup.sh`. O diretório
`~/lab/workspace` deve ser preservado se contiver código.
