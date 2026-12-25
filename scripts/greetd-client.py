#!/usr/bin/env python3
"""
Bulldoze 3.0 — Greetd IPC Helper & System Query Client
Provides user listing, desktop session discovery, and greetd socket authentication.
"""

import sys
import os
import json
import socket
import subprocess
import argparse
import shlex
import shutil

def get_temp_dir():
    return os.getenv("TMPDIR") or os.getenv("TEMP") or "/tmp"

def log_debug(msg):
    if os.getenv("DEBUG") or os.getenv("USER") == "greeter":
        log_file = os.path.join(get_temp_dir(), "bulldoze-greeter.log")
        with open(log_file, "a") as f:
            f.write(f"{msg}\n")

def get_hostname():
    try:
        if os.path.isfile("/etc/hostname"):
            with open("/etc/hostname", "r", encoding="utf-8") as f:
                h = f.read().strip()
                if h:
                    return h
    except Exception:
        pass
    try:
        return socket.gethostname()
    except Exception:
        return "bulldoze"

def list_system_users():
    """Finds all human users with UID >= 1000."""
    uid_min = 1000
    try:
        if os.path.isfile("/etc/login.defs"):
            with open("/etc/login.defs") as f:
                for line in f:
                    if line.startswith("UID_MIN"):
                        parts = line.split()
                        if len(parts) >= 2:
                            uid_min = int(parts[1])
    except Exception as e:
        log_debug(f"Error reading /etc/login.defs: {e}")

    hostname = get_hostname()
    users = []
    try:
        passwd_output = subprocess.check_output(["getent", "passwd"]).decode("utf-8").strip()
        for line in passwd_output.splitlines():
            parts = line.split(":")
            if len(parts) >= 6:
                uname = parts[0]
                uid = int(parts[2])
                gecos = parts[4].split(",")[0] if parts[4] else uname
                home = parts[5]

                if uid >= uid_min and uid < 65000 and os.path.isdir(home):
                    avatar = ""
                    as_icon = f"/var/lib/AccountsService/icons/{uname}"
                    if os.path.isfile(as_icon):
                        avatar = as_icon
                    elif os.path.isfile(f"{home}/.config/bulldoze/assets/avatar.png"):
                        avatar = f"{home}/.config/bulldoze/assets/avatar.png"
                    elif os.path.isfile(f"/var/cache/nwg-hello/{uname}.face"):
                        avatar = f"/var/cache/nwg-hello/{uname}.face"
                    elif os.path.isfile(f"/var/lib/greetd/{uname}.face"):
                        avatar = f"/var/lib/greetd/{uname}.face"
                    elif os.path.isfile(f"{home}/.face"):
                        avatar = f"{home}/.face"
                    elif os.path.isfile(f"{home}/.face.icon"):
                        avatar = f"{home}/.face.icon"

                    users.append({
                        "username": uname,
                        "displayName": gecos or uname,
                        "hostName": hostname,
                        "avatar": avatar,
                        "home": home
                    })
    except Exception as e:
        log_debug(f"Error listing users: {e}")

    return users

def parse_desktop_entry(path):
    """Parses .desktop file to extract session Name and Exec."""
    try:
        values = {}
        in_entry = False
        with open(path, "r", encoding="utf-8") as f:
            for raw_line in f:
                line = raw_line.strip()
                if line.startswith("[") and line.endswith("]"):
                    in_entry = line == "[Desktop Entry]"
                elif in_entry and "=" in line and not line.startswith("#"):
                    key, value = line.split("=", 1)
                    values.setdefault(key, value)
        session = {"file": path}
        if values.get("Name"):
            session["name"] = values["Name"]
        if values.get("Exec"):
            session["exec"] = values["Exec"]
        if values.get("TryExec"):
            session["try_exec"] = values["TryExec"]
        if values.get("Hidden", "false").lower() == "true" or values.get("NoDisplay", "false").lower() == "true":
            return None
        
        if "name" in session and "exec" in session:
            try:
                try_exec = shlex.split(session.get("try_exec", ""))
                if try_exec and not (os.path.isabs(try_exec[0]) and os.access(try_exec[0], os.X_OK)) and not shutil.which(try_exec[0]):
                    return None
                exec_args = shlex.split(session["exec"])
                if not exec_args:
                    return None
                executable = exec_args[0]
                if not ((os.path.isabs(executable) and os.access(executable, os.X_OK)) or shutil.which(executable)):
                    return None
            except ValueError:
                return None
            raw_name = session["name"]
            # Clean up display name
            if raw_name == "Hyprland (uwsm-managed)":
                session["name"] = "Hyprland (UWSM)"
            elif raw_name == "Hyprland":
                session["name"] = "Hyprland"

            name_lower = session["name"].lower()
            if "hyprland" in name_lower:
                session["icon"] = ""
            elif "sway" in name_lower:
                session["icon"] = ""
            elif "gnome" in name_lower:
                session["icon"] = ""
            elif "kde" in name_lower or "plasma" in name_lower:
                session["icon"] = ""
            elif "shell" in name_lower or "bash" in name_lower:
                session["icon"] = ""
            else:
                session["icon"] = ""
            return session
    except Exception as e:
        log_debug(f"Error reading {path}: {e}")
    return None

def list_desktop_sessions():
    """Scans /usr/share/wayland-sessions and /usr/share/xsessions with Hyprland priority."""
    session_dirs = [
        "/usr/share/wayland-sessions",
        "/usr/share/xsessions"
    ]
    sessions = []
    seen = set()

    for sdir in session_dirs:
        if os.path.isdir(sdir):
            try:
                for fname in sorted(os.listdir(sdir)):
                    if fname.endswith(".desktop"):
                        full_path = os.path.join(sdir, fname)
                        entry = parse_desktop_entry(full_path)
                        if entry and entry["exec"] not in seen:
                            seen.add(entry["exec"])
                            sessions.append(entry)
            except Exception as e:
                log_debug(f"Error scanning {sdir}: {e}")

    # Prioritize standard Hyprland first, then Hyprland (UWSM), then other sessions
    def session_sort_key(s):
        name = s.get("name", "").strip()
        fname = os.path.basename(s.get("file", "")).lower()
        if name == "Hyprland" or fname == "hyprland.desktop":
            return (0, name)
        if "hyprland" in name.lower():
            return (1, name)
        if "wayland" in s.get("file", "").lower():
            return (2, name)
        return (3, name)

    sessions.sort(key=session_sort_key)

    return sessions

def greetd_ipc_send(client, payload):
    """Sends JSON-RPC payload to greetd socket and receives JSON response."""
    msg = json.dumps(payload).encode("utf-8")
    length = len(msg).to_bytes(4, "little")
    client.sendall(length + msg)

    def recv_exact(size):
        chunks = bytearray()
        while len(chunks) < size:
            chunk = client.recv(size - len(chunks))
            if not chunk:
                raise ConnectionError("Socket connection closed unexpectedly")
            chunks.extend(chunk)
        return bytes(chunks)

    raw_len = recv_exact(4)
    resp_len = int.from_bytes(raw_len, "little")
    if resp_len > 1024 * 1024:
        raise ValueError("Resposta greetd excede o limite permitido")
    return json.loads(recv_exact(resp_len).decode("utf-8"))

def authenticate_and_launch(username, password, cmd):
    """Performs full handshake with greetd socket."""
    sock_path = os.getenv("GREETD_SOCK")
    if not sock_path or not os.path.exists(sock_path):
        return {"success": False, "error": "Serviço de autenticação indisponível"}

    try:
        client = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        client.settimeout(15)
        client.connect(sock_path)
        resp = greetd_ipc_send(client, {"type": "create_session", "username": username})
        if resp.get("type") == "error":
            return {"success": False, "error": resp.get("description", "Não foi possível iniciar a autenticação")}
        if resp.get("type") != "auth_message":
            return {"success": False, "error": "Resposta inesperada do serviço de autenticação"}

        prompts = 0
        while resp.get("type") == "auth_message":
            prompts += 1
            if prompts > 8:
                return {"success": False, "error": "O serviço de autenticação excedeu o limite de solicitações"}
            message_type = resp.get("auth_message_type", "secret")
            if message_type == "error":
                return {"success": False, "error": "O serviço de autenticação recusou a solicitação"}
            if message_type not in ("secret", "info"):
                return {"success": False, "error": "Tipo de solicitação de autenticação não suportado"}
            response = password if message_type == "secret" else ""
            resp = greetd_ipc_send(client, {"type": "post_auth_message_response", "response": response})
            if resp.get("type") == "error":
                return {"success": False, "error": "Autenticação recusada"}
        if resp.get("type") != "success":
            return {"success": False, "error": resp.get("description", "Falha na autenticação")}

        try:
            cmd_args = shlex.split(cmd)
        except ValueError:
            return {"success": False, "error": "Comando da sessão inválido"}
        # Desktop Entry field codes are not shell arguments for greetd.
        cmd_args = [part for part in cmd_args if not (part.startswith("%") and len(part) == 2)]
        if not cmd_args:
            return {"success": False, "error": "Comando da sessão vazio"}
        resp = greetd_ipc_send(client, {"type": "start_session", "cmd": cmd_args, "env": []})
        if resp.get("type") == "success":
            return {"success": True}
        else:
            return {"success": False, "error": resp.get("description", "Falha ao iniciar a sessão")}

    except Exception as e:
        log_debug(f"IPC exception: {type(e).__name__}: {e}")
        return {"success": False, "error": "Falha ao comunicar com o serviço de autenticação"}
    finally:
        try:
            client.close()
        except Exception:
            pass

def main():
    parser = argparse.ArgumentParser(description="Bulldoze Greetd Helper")
    parser.add_argument("action", choices=["users", "sessions", "login"], help="Action to perform")
    parser.add_argument("--user", help="Username for login")
    parser.add_argument("--password-stdin", action="store_true", help="Read password from stdin")
    parser.add_argument("--cmd", help="Command / Session executable to start")

    args = parser.parse_args()

    if args.action == "users":
        print(json.dumps(list_system_users()))
    elif args.action == "sessions":
        print(json.dumps(list_desktop_sessions()))
    elif args.action == "login":
        if not args.user or not args.cmd:
            print(json.dumps({"success": False, "error": "Parâmetros de login incompletos"}))
            sys.exit(1)
        if not args.password_stdin:
            print(json.dumps({"success": False, "error": "Senha deve ser enviada por stdin"}))
            sys.exit(1)
        password = sys.stdin.readline().rstrip("\r\n")
        res = authenticate_and_launch(args.user, password, args.cmd)
        print(json.dumps(res))

if __name__ == "__main__":
    main()
