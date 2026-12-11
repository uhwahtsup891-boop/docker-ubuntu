FROM --platform=linux/amd64 ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive
RUN apt update -y && apt install --no-install-recommends -y xfce4 xfce4-goodies tigervnc-standalone-server novnc websockify sudo xterm init systemd snapd vim net-tools curl wget git tzdata
RUN apt update -y && apt install -y dbus-x11 x11-utils x11-xserver-utils x11-apps
RUN apt install software-properties-common -y
RUN add-apt-repository ppa:mozillateam/ppa -y
RUN echo 'Package: *' >> /etc/apt/preferences.d/mozilla-firefox
RUN echo 'Pin: release o=LP-PPA-mozillateam' >> /etc/apt/preferences.d/mozilla-firefox
RUN echo 'Pin-Priority: 1001' >> /etc/apt/preferences.d/mozilla-firefox
RUN echo 'Unattended-Upgrade::Allowed-Origins:: "LP-PPA-mozillateam:jammy";' | tee /etc/apt/apt.conf.d/51unattended-upgrades-firefox
RUN apt update -y && apt install -y firefox
RUN mkdir -p /usr/lib/firefox/browser/defaults/preferences && printf '%s\n' \
 'pref("dom.ipc.processCount", 1);' \
 'pref("fission.autostart", false);' \
 'pref("browser.cache.disk.enable", false);' \
 'pref("browser.cache.memory.capacity", 32768);' \
 'pref("browser.sessionhistory.max_total_viewers", 0);' \
 'pref("browser.tabs.unloadOnLowMemory", true);' \
 'pref("media.memory_cache_max_size", 16384);' \
 'pref("browser.startup.homepage_override.mstone", "ignore");' \
 'pref("browser.sessionstore.max_tabs_undo", 0);' \
 'pref("browser.sessionstore.interval", 120000);' \
 'pref("browser.safebrowsing.malware.enabled", false);' \
 'pref("browser.safebrowsing.phishing.enabled", false);' \
 'pref("browser.safebrowsing.downloads.enabled", false);' \
 'pref("datareporting.healthreport.uploadEnabled", false);' \
 'pref("toolkit.telemetry.enabled", false);' \
 'pref("extensions.pocket.enabled", false);' \
 'pref("browser.newtabpage.activity-stream.feeds.section.topstories", false);' \
 'pref("image.mem.max_decoded_image_kb", 65536);' \
 'pref("layers.acceleration.disabled", true);' \
 'pref("gfx.canvas.accelerated", false);' \
 'pref("javascript.options.mem.high_water_mark", 64);' \
 'pref("general.smoothScroll", false);' \
 > /usr/lib/firefox/browser/defaults/preferences/lean.js
RUN apt update -y && apt install -y xubuntu-icon-theme
RUN touch /root/.Xauthority
# Lighter desktop: no compositor, no unneeded autostart daemons
RUN mkdir -p /root/.config/xfce4/xfconf/xfce-perchannel-xml && printf '%s\n' \
 '<?xml version="1.0" encoding="UTF-8"?>' \
 '<channel name="xfwm4" version="1.0"><property name="general" type="empty">' \
 '<property name="use_compositing" type="bool" value="false"/></property></channel>' \
 > /root/.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml
RUN mkdir -p /root/.config/autostart && for f in xfce4-power-manager xfce4-screensaver light-locker xfce4-notifyd print-applet xfce4-clipman-plugin blueman; do printf '[Desktop Entry]\nHidden=true\n' > /root/.config/autostart/$f.desktop; done
# noVNC: autoconnect, scale to window, low quality/high compression for speed
RUN printf '<meta http-equiv="refresh" content="0;url=vnc.html?autoconnect=true&resize=scale&quality=4&compression=7">' > /usr/share/novnc/index.html
EXPOSE 5901
EXPOSE 6080
COPY start.sh /start.sh
RUN chmod +x /start.sh
CMD ["/bin/bash", "/start.sh"]
