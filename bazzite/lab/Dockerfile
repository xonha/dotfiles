FROM archlinux:latest

# The build context is the dotfiles repository. Copy the shared setup modules
# used by a regular machine so Lab follows the same bootstrap, package
# and login-shell workflow.
COPY setup/_shared.sh \
     setup/yay.sh setup/pkg_server.sh \
     setup/bash.sh /opt/dotfiles-setup/
COPY bazzite/lab/containers.conf /etc/containers/containers.conf.d/10-lab.conf
# Install only the container runtime/bootstrap prerequisites. The shared
# package stage below installs all development packages.
RUN pacman -Syu --noconfirm \
    && pacman -S --noconfirm --needed \
      base-devel git curl openssh sudo less which unzip zip ca-certificates \
      python python-pip github-cli kitty-terminfo mesa fontconfig

# Set UTF-8 locale so Neovim renders Unicode/Nerd Font glyphs correctly
ENV LANG=C.UTF-8
ENV LC_ALL=C.UTF-8
ENV DOTFILES_REPO=https://github.com/xonha/dotfiles.git

# Configure SSH server
RUN ssh-keygen -A \
    && sed -i 's/#PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config \
    && sed -i 's/#PasswordAuthentication.*/PasswordAuthentication no/' /etc/ssh/sshd_config \
    && echo 'AcceptEnv TERM' >> /etc/ssh/sshd_config \
    && echo 'SetEnv LANG=C.UTF-8' >> /etc/ssh/sshd_config \
    && echo 'SetEnv LC_ALL=C.UTF-8' >> /etc/ssh/sshd_config

# Create the development user. The shared login-shell stage sets its final
# shell after Bash has been validated by the shared login-shell stage.
ARG USERNAME=henrique
ARG UID=1000
ARG GID=1000
RUN groupadd -g ${GID} ${USERNAME} \
    && useradd -m -u ${UID} -g ${GID} -s /bin/bash ${USERNAME} \
    && echo "${USERNAME} ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/${USERNAME} \
    && chmod 440 /etc/sudoers.d/${USERNAME}

# Nested rootless Podman may only use IDs the outer keep-id namespace maps:
# 0-65536, where ${UID} is the user itself. useradd's default 100000+ range is
# unmapped, so delegate every other mapped ID instead.
RUN printf '%s:1:%s\n%s:%s:%s\n' \
      "${USERNAME}" "$((UID - 1))" "${USERNAME}" "$((UID + 1))" "$((65535 - UID))" \
    | tee /etc/subuid > /etc/subgid

# Run the same user-level stages as a regular installation. Lab uses the
# shared CLI package stage; client services are installed only on Omarchy.
USER ${USERNAME}
ENV USER=${USERNAME}
RUN /bin/bash -o pipefail -c 'source /opt/dotfiles-setup/yay.sh && run \
      && source /opt/dotfiles-setup/pkg_server.sh && run \
      && source /opt/dotfiles-setup/bash.sh && run \
      && (yay -S --needed --noconfirm blesh || true)'

USER root
# Prefer the stable AUR package above. Plain Arch mirrors do not provide
# blesh, so keep an upstream build as a deterministic fallback for image
# builds where the AUR package is temporarily unavailable.
RUN if [[ ! -r /usr/share/blesh/ble.sh ]]; then \
      git clone --recursive --depth 1 --shallow-submodules \
        https://github.com/akinomyoga/ble.sh.git /tmp/ble.sh \
      && make -C /tmp/ble.sh install PREFIX=/usr/local \
      && rm -rf /tmp/ble.sh; \
    fi
# Shared libraries for headless Chromium (Playwright screenshots and browser
# tests). Lab has no desktop, so nothing else pulls them in.
RUN pacman -S --noconfirm --needed \
      nss nspr at-spi2-core libxcomposite libxdamage libxfixes libxrandr \
      alsa-lib libxkbcommon
RUN pacman -Scc --noconfirm

# Install the SSH healthcheck used by the Quadlet container health policy.
COPY bazzite/lab/ssh-healthcheck.sh /usr/local/bin/lab-ssh-healthcheck
RUN chmod 0755 /usr/local/bin/lab-ssh-healthcheck

# Create startup script to run SSH and keep container alive (as root)
RUN echo '#!/bin/bash' > /start.sh \
    && echo "install -d -m 700 -o ${USERNAME} -g ${USERNAME} /home/${USERNAME}/.ssh" >> /start.sh \
    && echo "install -m 600 -o ${USERNAME} -g ${USERNAME} /run/host_ssh_key /home/${USERNAME}/.ssh/authorized_keys" >> /start.sh \
    && echo "install -d -m 755 -o ${USERNAME} -g ${USERNAME} /home/${USERNAME}/.config" >> /start.sh \
    && echo "if [[ ! -d /home/${USERNAME}/dotfiles/.git ]]; then runuser -u ${USERNAME} -- git clone \"${DOTFILES_REPO}\" /home/${USERNAME}/dotfiles; fi" >> /start.sh \
    && echo "install -d -m 700 -o ${USERNAME} -g ${USERNAME} /run/user/${UID}" >> /start.sh \
    && echo "runuser -u ${USERNAME} -- env XDG_RUNTIME_DIR=/run/user/${UID} podman system service --time=0 &" >> /start.sh \
    && echo "runuser -u ${USERNAME} -- bash -lc 'cd /home/${USERNAME}/dotfiles && test -f config/bash.conf && test -f config/tmux.conf && test -f config/starship.toml && (test -r /usr/share/blesh/ble.sh || test -r /usr/local/share/blesh/ble.sh) && bash setup/apply_mise_dotfiles.sh --backup-conflicts --yes'" >> /start.sh \
    && echo "runuser -u ${USERNAME} -- bash -lc 'cd /home/${USERNAME}/dotfiles && bash setup/rtk.sh' || echo 'rtk setup failed; continuing'" >> /start.sh \
    && echo '/usr/bin/ssh-keygen -A' >> /start.sh \
    && echo 'exec /usr/sbin/sshd -D -e' >> /start.sh \
    && chmod +x /start.sh
WORKDIR /workspace

# Start SSH server and keep container alive
CMD ["/start.sh"]
