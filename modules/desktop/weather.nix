# The weather in polybar, from Open-Meteo (free, no API key): now / feels
# like, wind and today's high / low; a click opens a 7-day forecast in rofi.
# The place's coordinates are a host fact (dotfiles.weather).
{ config, lib, pkgs, ... }:
let
  cfg = config.dotfiles.weather;
  inherit (import ../../lib { inherit lib; }) nord md barIcon;
  curl = "${pkgs.curl}/bin/curl";
  jq = "${pkgs.jq}/bin/jq";

  url = "https://api.open-meteo.com/v1/forecast"
    + "?latitude=${toString cfg.latitude}&longitude=${toString cfg.longitude}"
    + "&current=temperature_2m,apparent_temperature,weather_code,wind_speed_10m,is_day"
    + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,wind_speed_10m_max"
    + "&timezone=auto&forecast_days=7";

  # Shared by both scripts: refresh the cached forecast every 15 minutes,
  # keep the old one when offline, and give up on it after 3 hours.
  # sky CODE IS_DAY prints "color glyph" for a WMO weather code.
  common = ''
    cache=''${XDG_CACHE_HOME:-$HOME/.cache}/weather.json
    age() { echo $(( $(date +%s) - $(stat -c %Y "$cache" 2>/dev/null || echo 0) )); }
    if [ "$(age)" -ge 900 ]; then
      tmp=$(mktemp)
      if ${curl} -sf -m 10 -A weather "${url}" -o "$tmp" && ${jq} -e .current "$tmp" >/dev/null; then
        mv "$tmp" "$cache"
      else
        rm -f "$tmp"
      fi
    fi
    [ "$(age)" -lt 10800 ] || cache=

    sky() {
      case $1 in
        0|1) [ "$2" = 1 ] && echo "${nord.yellow} ${md "f0599"}" || echo "${nord.frost3} ${md "f0594"}" ;; # clear
        2) [ "$2" = 1 ] && echo "${nord.yellow} ${md "f0595"}" || echo "${nord.frost3} ${md "f0f31"}" ;; # partly cloudy
        3) echo "${nord.fg} ${md "f0590"}" ;; # overcast
        45|48) echo "${nord.frost1} ${md "f0591"}" ;; # fog
        65|67|82) echo "${nord.frost4} ${md "f0596"}" ;; # heavy rain
        5?|6?|8[01]) echo "${nord.accent} ${md "f0597"}" ;; # drizzle, rain, showers
        7?|85|86) echo "${nord.fg} ${md "f0598"}" ;; # snow
        95) echo "${nord.yellow} ${md "f067e"}" ;; # thunderstorm
        96|99) echo "${nord.yellow} ${md "f0592"}" ;; # thunderstorm with hail
        *) echo "${nord.fg} ${md "f0590"}" ;;
      esac
    }
  '';

  # The bar: icon 1°/-3°  wind 8  8° -1° (now / feels like, wind in km/h,
  # today's high and low in bold); nothing offline
  weatherStatus = pkgs.writeShellScript "weather-status" ''
    ${common}
    [ -n "$cache" ] || exit 0
    # round+0 turns -0 into 0
    IFS=$'\t' read -r t feels wind code day hi lo < <(${jq} -r '[
      (.current | .temperature_2m, .apparent_temperature, .wind_speed_10m | round + 0),
      .current.weather_code, .current.is_day,
      (.daily | .temperature_2m_max[0], .temperature_2m_min[0] | round + 0)] | @tsv' "$cache")
    read -r color glyph < <(sky "$code" "$day")
    icon() { printf '%%{F%s}%%{T3}%s%%{T-}%%{F-}' "$1" "$2"; }
    bold() { printf '%%{F%s}%%{T4}%s°%%{T-}%%{F-}' "$1" "$2"; }
    echo "$(icon "$color" "$glyph") ''${t}°/''${feels}°" \
      " ${barIcon nord.frost3 (md "f059d")} ''${wind}" \
      " $(bold "${nord.orange}" "$hi") $(bold "${nord.frost3}" "$lo")"
  '';

  # The click: now and the next 7 days in rofi
  weatherMenu = pkgs.writeShellScript "weather-menu" ''
    ${common}
    if [ -z "$cache" ]; then
      rofi -e "No weather data (offline?)"
      exit 0
    fi
    span() { printf '<span color="%s">%s</span>' "$1" "$2"; }
    {
      IFS=$'\t' read -r t feels wind code day < <(${jq} -r '.current |
        [(.temperature_2m, .apparent_temperature, .wind_speed_10m | round + 0),
         .weather_code, .is_day] | @tsv' "$cache")
      read -r color glyph < <(sky "$code" "$day")
      printf 'Now       %s  %s°, feels %s°, wind %s km/h\n' "$(span "$color" "$glyph")" "$t" "$feels" "$wind"

      i=0
      ${jq} -r '.daily | range(0; .time | length) as $i |
        [.time[$i], .weather_code[$i],
         (.temperature_2m_max[$i], .temperature_2m_min[$i], .precipitation_probability_max[$i] // 0,
          .wind_speed_10m_max[$i] | round + 0)] | @tsv' "$cache" |
      while IFS=$'\t' read -r date code hi lo rain wind; do
        case $i in 0) name=Today ;; 1) name=Tomorrow ;; *) name=$(date -d "$date" '+%a %d') ;; esac
        read -r color glyph < <(sky "$code" 1)
        printf '%-9s %s  %s %3s°  %s %3s°   rain %3s%%   wind %3s km/h\n' "$name" "$(span "$color" "$glyph")" \
          "$(span "${nord.orange}" "${md "f005d"}")" "$hi" "$(span "${nord.frost3}" "${md "f0045"}")" "$lo" "$rain" "$wind"
        i=$((i + 1))
      done
    } | rofi -dmenu -markup-rows -no-custom -p "${cfg.place}" >/dev/null
  '';
in
{
  options.dotfiles.weather = {
    enable = lib.mkEnableOption "the weather in polybar, from Open-Meteo";
    latitude = lib.mkOption {
      type = lib.types.float;
      example = 40.18;
      description = "Latitude of the place to show the weather for.";
    };
    longitude = lib.mkOption {
      type = lib.types.float;
      example = 44.51;
      description = "Longitude of the place to show the weather for.";
    };
    place = lib.mkOption {
      type = lib.types.str;
      default = "Weather";
      description = "Name of the place, the forecast menu's prompt.";
    };
  };

  config = lib.mkIf (config.dotfiles.desktop.enable && cfg.enable) {
    services.polybar.settings."module/weather" = {
      type = "custom/script";
      exec = weatherStatus;
      # Cheap: it only fetches when the cache is 15 minutes old
      interval = 60;
      click.left = "${weatherMenu} &";
    };
  };
}
