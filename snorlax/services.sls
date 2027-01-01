{% set token = salt.pillar.get("snorlax_token", "") %}
{% set weather_api = salt.pillar.get("openWeatherApiKey", "") %}
{% set tmdb_api = salt.pillar.get("tmdbApiKey", "") %}
{% set opencritic_api = salt.pillar.get("openCriticApiKey", "") %}
{% set omdb_api = salt.pillar.get("omdbApiKey", "") %}
{% set rawg_api = salt.pillar.get("rawgApiKey", "") %}
{% set mdblist_api = salt.pillar.get("mdblistApiKey", "") %}
{% set serp_api = salt.pillar.get("serpApiKey", "") %}

snorlax|python|deps:
  pkg.installed:
    - pkgs:
      - python3
      - python3-pip
      - python3-venv

snorlax|venv|create:
  virtualenv.managed:
    - name: /home/snorlax/venv
    - user: snorlax
    - venv_module: venv
    - require:
      - pkg: snorlax|python|deps
      - user: snorlax|user

snorlax|pip|requirements:
  pip.installed:
    - requirements: /home/snorlax/bot/requirements.txt
    - bin_env: /home/snorlax/venv
    - user: snorlax
    - onlyif: test -f /home/snorlax/bot/requirements.txt
    - require:
      - virtualenv: snorlax|venv|create

snorlax|bot|env:
  file.managed:
    - name: /home/snorlax/bot.env
    - user: snorlax
    - group: snorlax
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
      - user: snorlax|user

snorlax|bot|sudoers:
  file.managed:
    - name: /etc/sudoers.d/snorlax-restart
    - user: root
    - group: root
    - mode: '0440'
    - check_cmd: /usr/sbin/visudo -cf
    - contents: |
        snorlax ALL=(root) NOPASSWD: /usr/bin/systemctl restart snorlax
    - require:
      - user: snorlax|user

snorlax|bot|service:
  file.managed:
    - name: /etc/systemd/system/snorlax.service
    - contents: |
        [Unit]
        Description=Snorlax Discord bot
        After=network-online.target
        Wants=network-online.target

        [Service]
        User=snorlax
        WorkingDirectory=/home/snorlax/bot
        EnvironmentFile=/home/snorlax/bot.env
        ExecStart=/home/snorlax/venv/bin/python main.py
        Restart=on-failure
        RestartSec=10

        [Install]
        WantedBy=multi-user.target

snorlax|bot|service_watcher_running:
  service.dead:
    - name: snorlax-restart.path
    - enable: False
    - onlyif: test -f /etc/systemd/system/snorlax-restart.path

snorlax|bot|service_watcher:
  file.absent:
    - name: /etc/systemd/system/snorlax-restart.path
    - require:
      - service: snorlax|bot|service_watcher_running

snorlax|bot|service_restarter:
  file.absent:
    - name: /etc/systemd/system/snorlax-restart.service
    - require:
      - service: snorlax|bot|service_watcher_running

snorlax|systemd|reload:
  cmd.run:
    - name: systemctl daemon-reload
    - onchanges:
      - file: snorlax|bot|service
      - file: snorlax|bot|service_watcher
      - file: snorlax|bot|service_restarter

snorlax|bot|service_running:
  service.running:
    - name: snorlax
    - enable: True
    - require:
      - virtualenv: snorlax|venv|create
      - pip: snorlax|pip|requirements
      - file: snorlax|bot|sudoers
      - cmd: snorlax|systemd|reload
    - watch:
      - file: snorlax|bot|service
      - file: snorlax|bot|env
