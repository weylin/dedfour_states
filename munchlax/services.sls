{% set token = salt.pillar.get("munchlax_token", "") %}
{% set weather_api = salt.pillar.get("openWeatherApiKey", "") %}
{% set tmdb_api = salt.pillar.get("tmdbApiKey", "") %}
{% set opencritic_api = salt.pillar.get("openCriticApiKey", "") %}
{% set omdb_api = salt.pillar.get("omdbApiKey", "") %}
{% set rawg_api = salt.pillar.get("rawgApiKey", "") %}
{% set mdblist_api = salt.pillar.get("mdblistApiKey", "") %}
{% set serp_api = salt.pillar.get("serpApiKey", "") %}

munchlax|python|deps:
  pkg.installed:
    - pkgs:
      - python3
      - python3-pip
      - python3-venv

munchlax|venv|create:
  virtualenv.managed:
    - name: /home/munchlax/venv
    - user: munchlax
    - venv_module: venv
    - require:
      - pkg: munchlax|python|deps
      - user: munchlax|user

munchlax|pip|requirements:
  pip.installed:
    - requirements: /home/munchlax/bot/requirements.txt
    - bin_env: /home/munchlax/venv
    - user: munchlax
    - onlyif: test -f /home/munchlax/bot/requirements.txt
    - require:
      - virtualenv: munchlax|venv|create

munchlax|bot|env:
  file.managed:
    - name: /home/munchlax/bot.env
    - user: munchlax
    - group: munchlax
    - mode: '0600'
    - show_changes: False
    - contents: |
        discordApiKey={{ token }}
        openWeatherApiKey={{ weather_api }}
        tmdbApiKey={{ tmdb_api }}
        openCriticApiKey={{ opencritic_api }}
        omdbApiKey={{ omdb_api }}
        rawgApiKey={{ rawg_api }}
        mdblistApiKey={{ mdblist_api }}
        serpApiKey={{ serp_api }}
    - require:
      - user: munchlax|user

munchlax|bot|sudoers:
  file.managed:
    - name: /etc/sudoers.d/munchlax-restart
    - user: root
    - group: root
    - mode: '0440'
    - check_cmd: /usr/sbin/visudo -cf
    - contents: |
        munchlax ALL=(root) NOPASSWD: /usr/bin/systemctl restart munchlax
    - require:
      - user: munchlax|user

munchlax|bot|service:
  file.managed:
    - name: /etc/systemd/system/munchlax.service
    - contents: |
        [Unit]
        Description=Munchlax Discord bot
        After=network-online.target
        Wants=network-online.target

        [Service]
        User=munchlax
        WorkingDirectory=/home/munchlax/bot
        EnvironmentFile=/home/munchlax/bot.env
        ExecStart=/home/munchlax/venv/bin/python main.py
        Restart=on-failure
        RestartSec=10

        [Install]
        WantedBy=multi-user.target

munchlax|bot|service_watcher_running:
  service.dead:
    - name: munchlax-restart.path
    - enable: False
    - onlyif: test -f /etc/systemd/system/munchlax-restart.path

munchlax|bot|service_watcher:
  file.absent:
    - name: /etc/systemd/system/munchlax-restart.path
    - require:
      - service: munchlax|bot|service_watcher_running

munchlax|bot|service_restarter:
  file.absent:
    - name: /etc/systemd/system/munchlax-restart.service
    - require:
      - service: munchlax|bot|service_watcher_running

munchlax|systemd|reload:
  cmd.run:
    - name: systemctl daemon-reload
    - onchanges:
      - file: munchlax|bot|service
      - file: munchlax|bot|service_watcher
      - file: munchlax|bot|service_restarter

munchlax|bot|service_running:
  service.running:
    - name: munchlax
    - enable: True
    - require:
      - virtualenv: munchlax|venv|create
      - pip: munchlax|pip|requirements
      - file: munchlax|bot|sudoers
      - cmd: munchlax|systemd|reload
    - watch:
      - file: munchlax|bot|service
      - file: munchlax|bot|env
