# Epics Docker Console

A Docker image providing a full Ubuntu 24.04 LXDE desktop environment accessible via web browser (noVNC) or VNC client, designed for EPICS control system applications.

## Features

### Desktop Environment
- **Ubuntu 24.04** base with LXDE lightweight desktop
- **VNC Server** (x11vnc) on port 5900
- **Web-based VNC** (noVNC) on port 80 - accessible via browser
- **Xvfb** - Virtual framebuffer for headless operation
- Arc GTK theme with modern appearance

### Pre-installed Tools
- **Ansible** - For automated configuration and software installation
- **Python 3** with pip and venv support
- **Git** - Version control
- **Java Runtime** - Can be installed via Ansible
- **Phoebus** - To be installed via Ansible playbook
- Development tools: vim, curl, wget, ssh client
- Network utilities: ping, telnet, net-tools

### System Components
- **Nginx** - Web server for noVNC frontend
- **Supervisor** - Process manager for all services
- **Tini** - Init system for proper signal handling
- **dbus** and X11 utilities

## Architecture

### Multi-stage Build
1. **Builder Stage**: Builds the noVNC web frontend using Node.js 20.x and Yarn
2. **Final Stage**: Creates the runtime image with all desktop components

### Service Management
Supervisor manages multiple processes:
- `Xvfb` - Virtual X server (default: 1400x800 resolution)
- `x11vnc` - VNC server for remote access
- `lxsession` - LXDE desktop session
- `nginx` - Web server for noVNC interface
- `lxterminal` - Auto-starts if OPI startup script exists

## Build Arguments

Customize the image at build time:

```bash
docker build \
  --build-arg VNC_PASSWORD=yourpassword \
  --build-arg RESOLUTION=1920x1080 \
  --build-arg USERADD=myuser \
  --build-arg USERUID=1001 \
  --build-arg USERGID=1001 \
  -t epics-console .
```

| Argument | Default | Description |
|----------|---------|-------------|
| `VNC_PASSWORD` | `epics` | Password for VNC and user login |
| `RESOLUTION` | `1400x800` | Virtual display resolution |
| `USERADD` | `epics` | Username to create |
| `USERGROUP` | `epics` | Primary group name |
| `USERHOME` | `/home/epics` | User home directory |
| `USERUID` | `1000` | User ID |
| `USERGID` | `1000` | Group ID |

## Environment Variables

### Runtime Configuration

| Variable | Default | Description |
|----------|---------|-------------|
| `OPIHOME` | `/home/epics/opi` | Directory containing OPI files |
| `OPISTART` | `start.sh` | Startup script name to execute |
| `PHOEBUSINI` | - | Path to Phoebus settings file |

### EPICS Configuration
Set these via ConfigMap or environment:
- `EPICS_CA_ADDR_LIST` - Channel Access gateway addresses
- `EPICS_CA_AUTO_ADDR_LIST` - Set to "NO" when using gateway

## Usage

### Basic Run

```bash
docker run -d \
  -p 8090:80 \
  -p 5900:5900 \
  --name epics-console \
  baltig.infn.it:4567/epics-containers/epics-docker-console:latest
```

Access via:
- **Web Browser**: http://localhost:8090 (user/pass: epics/epics)
- **VNC Client**: localhost:5900 (password: epics)

### With OPI Repository

```bash
docker run -d \
  -p 8090:80 \
  -v /path/to/opi:/home/epics/opi:ro \
  -e OPIHOME=/home/epics/opi \
  -e OPISTART=start.sh \
  epics-console
```

If `$OPIHOME/$OPISTART` exists and is executable:
- A desktop shortcut is created
- The script is added to LXDE autostart
- A terminal launches it automatically

### With Ansible Configuration

Mount an Ansible playbook and run it during container startup:

```bash
docker run -d \
  -p 8090:80 \
  -v /path/to/ansible:/ansible:ro \
  -e ANSIBLE_PLAYBOOK=/ansible/configure.yml \
  epics-console
```

## Kubernetes/OpenShift Deployment

Use the companion Helm chart [epics-console-chart](../epics-console-chart) which:
- Clones OPI repository in init container
- Runs Ansible playbook to configure console
- Provides persistent volumes for data
- Configures ingress/route for web access

See [epics-console-chart README](../epics-console-chart/README.md) for details.

## Directory Structure

```
/home/epics/
├── Desktop/          # LXDE desktop shortcuts
├── opi/              # OPI files (mounted volume)
├── .config/
│   └── lxsession/
│       └── LXDE/
│           └── autostart  # Auto-launch applications
└── .local/
    └── share/
        └── applications/  # Application launchers
```

## Customization

### Installing Additional Software

Create an Ansible playbook:

```yaml
- name: Configure EPICS Console
  hosts: localhost
  tasks:
    - name: Install Phoebus
      # Your Phoebus installation tasks
      
    - name: Install EPICS tools
      # Your EPICS tools installation
```

Mount and execute during startup:
```bash
docker run -v ./playbook.yml:/playbook.yml \
  --entrypoint /bin/bash \
  epics-console \
  -c "ansible-playbook /playbook.yml && /start_simple.sh"
```

### Changing Resolution

Rebuild with different resolution:
```bash
docker build --build-arg RESOLUTION=1920x1080 -t epics-console:hd .
```

Or override at runtime (requires modifying startup script).

## Integration with EPICS

The image is designed to work with:
- **Phoebus** - Modern CS-Studio replacement
- **Channel Access** - Via EPICS_CA_* environment variables
- **PV Access** - Supported by Phoebus
- **Ansible roles** - For automated console configuration

Example configuration flow:
1. Container starts with LXDE desktop
2. Init container clones OPI repository
3. Ansible playbook installs and configures Phoebus
4. Phoebus launches with specified OPI files
5. Users access via web browser or VNC

## Security Notes

- Default password is `epics` - **change in production**
- User has passwordless sudo access
- VNC is unencrypted - use over trusted networks or tunnel through SSH/VPN
- For production, consider:
  - Using secrets for passwords
  - Enabling VNC encryption
  - Restricting network access
  - Running as non-root user (already default: epics)

## Healthcheck

Built-in healthcheck queries the noVNC backend:
- Interval: 60 seconds
- Timeout: 5 seconds
- Command: `curl http://127.0.0.1:6079/api/health`

## Building

```bash
./build.sh
```

Or manually:
```bash
docker build -t baltig.infn.it:4567/epics-containers/epics-docker-console:latest .
```

## Troubleshooting

### Check running services
```bash
docker exec -it epics-console supervisorctl status
```

### View logs
```bash
docker exec -it epics-console tail -f /var/log/supervisor/*.log
```

### Access terminal
```bash
docker exec -it epics-console bash
```

### VNC connection issues
- Verify port 5900 is exposed and accessible
- Check VNC password: `docker exec epics-console cat /.password1`
- Check x11vnc logs: `docker exec epics-console supervisorctl tail x11vnc`

## Credits

- **Author**: Andrea Michelotti (andrea.michelotti@infn.it)
- **noVNC**: Browser-based VNC client
- **LXDE**: Lightweight X11 Desktop Environment

## License

See LICENSE file for details.

