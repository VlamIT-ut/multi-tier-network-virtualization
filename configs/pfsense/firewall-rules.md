# pfSense Firewall Rules — Multi-Tier Network Lab

> Tài liệu này ghi lại các chính sách tường lửa đã triển khai trên pfSense CE 2.7.2  
> Nguyên tắc áp dụng: **Default Deny** + **Least Privilege**  
> Interface vật lý: `em0` (WAN) · `em1` (LAN Trunk — VLAN aware)

---

## Thông tin pfSense

| Thông số | Giá trị |
|---|---|
| Hostname | pfsense.hcm.local |
| WAN Interface | em0 — IP NAT từ VMware (192.168.100.x) |
| LAN Interface | em1 — VLAN Trunk (vmbr1) |
| Web GUI | https://10.10.99.1 |
| DNS nội bộ | 10.10.99.10 (DC1) |
| Timezone | Asia/Ho_Chi_Minh |

---

## VLAN Interfaces

| Interface | VLAN Tag | Subnet | Gateway | Vai trò |
|---|---|---|---|---|
| DMZ | 10 | 10.10.10.0/24 | 10.10.10.1 | Nginx HA Reverse Proxy |
| APP | 20 | 10.10.20.0/24 | 10.10.20.1 | IIS Web Server, File Server |
| DATA (DB) | 30 | 10.10.30.0/24 | 10.10.30.1 | MySQL Master/Slave |
| USER | 40 | 10.10.40.0/24 | 10.10.40.1 | Client workstations |
| MGMT | 99 | 10.10.99.0/24 | 10.10.99.1 | DC1, NW-SRV, Admin PC |
| VPN (WireGuard) | — | 10.10.55.0/24 | — | Remote Admin tunnel |

---

## NAT Port Forwarding

| Interface | Protocol | Dest Port | NAT IP | NAT Port | Mục đích |
|---|---|---|---|---|---|
| WAN | TCP | 80 (HTTP) | 10.10.10.10 (VIP) | 80 | Forward Web traffic vào Nginx HA |
| WAN | TCP | 443 (HTTPS) | 10.10.10.10 (VIP) | 443 | Forward HTTPS vào Nginx HA |
| WAN | UDP | 51820 | pfSense (This Firewall) | 51820 | WireGuard VPN endpoint |

> **Lưu ý:** Không NAT bất kỳ cổng quản trị nào (SSH/RDP/WebGUI) ra WAN — truy cập quản trị chỉ qua VPN tunnel.

---

## Firewall Rules — Chi tiết từng Zone

### WAN
| Action | Protocol | Source | Destination | Port | Ghi chú |
|---|---|---|---|---|---|
| ALLOW | TCP | any | WAN address | 80, 443 | Tự động tạo kèm NAT rule |
| ALLOW | UDP | any | WAN address | 51820 | WireGuard handshake |
| BLOCK | any | any | any | any | Default Deny — chặn tất cả còn lại |

---

### WireGuard (VPN Tunnel — 10.10.55.0/24)
| Action | Protocol | Source | Destination | Port | Ghi chú |
|---|---|---|---|---|---|
| ALLOW | TCP | VPN subnets | MGMT subnets | 443 (HTTPS) | Truy cập Web GUI pfSense |
| ALLOW | TCP | VPN subnets | MGMT subnets | 22 (SSH) | SSH vào DC1, NW-SRV |
| ALLOW | TCP | VPN subnets | MGMT subnets | 3389 (RDP) | RDP vào DC1, Admin PC |
| ALLOW | TCP | VPN subnets | DMZ subnets | 80, 443 | Admin kiểm tra Nginx |
| ALLOW | TCP | VPN subnets | APP subnets | 80, 443 | Admin kiểm tra IIS |
| ALLOW | TCP | VPN subnets | APP subnets | 22 (SSH) | SSH vào Web/File Server |
| ALLOW | TCP | VPN subnets | DATA (DB) subnets | 22 (SSH) | SSH vào MySQL nodes |
| ALLOW | ICMP | VPN subnets | any | — | Ping để troubleshoot |
| BLOCK | any | any | any | any | Default Deny |

---

### MGMT (VLAN 99 — 10.10.99.0/24)
| Action | Protocol | Source | Destination | Port | Ghi chú |
|---|---|---|---|---|---|
| ALLOW | any | MGMT subnets | any | any | Admin có quyền truy cập toàn bộ zones để quản trị, giám sát, backup |
| BLOCK | any | any | any | any | Default Deny |

---

### DMZ (VLAN 10 — 10.10.10.0/24)
| Action | Protocol | Source | Destination | Port | Ghi chú |
|---|---|---|---|---|---|
| ALLOW | TCP | DMZ subnets | 10.10.20.11 (WEB-SRV) | 80 | Nginx Proxy Pass → IIS (SSL Offloading) |
| ALLOW | TCP | DMZ subnets | MGMT subnets (DC1) | 53 (DNS) | Nginx phân giải tên miền nội bộ |
| BLOCK | any | DMZ subnets | DATA subnets | any | DMZ không được truy cập trực tiếp Database |
| BLOCK | any | DMZ subnets | MGMT subnets | any | DMZ không được truy cập vùng quản trị (trừ DNS) |
| BLOCK | any | any | any | any | Default Deny |

---

### APP (VLAN 20 — 10.10.20.0/24)
| Action | Protocol | Source | Destination | Port | Ghi chú |
|---|---|---|---|---|---|
| ALLOW | TCP | 10.10.20.11 (WEB-SRV) | 10.10.30.10 (MySQL Master) | 3306 | IIS kết nối Database |
| ALLOW | TCP/UDP | APP subnets | 10.10.99.10 (DC1) | AD Services (88, 389, 445, 636) | Xác thực Kerberos, LDAP |
| ALLOW | TCP | APP subnets | 10.10.99.10 (DC1) | 53 (DNS) | Phân giải tên miền nội bộ |
| BLOCK | any | APP subnets | any WAN | any | Chặn App servers kết nối Internet trực tiếp |
| BLOCK | any | any | any | any | Default Deny |

---

### DATA / DB (VLAN 30 — 10.10.30.0/24)
| Action | Protocol | Source | Destination | Port | Ghi chú |
|---|---|---|---|---|---|
| ALLOW | TCP | 10.10.30.10 (Master) | 10.10.30.11 (Slave) | 3306 | MySQL Binary Log Replication |
| ALLOW | TCP | 10.10.30.11 (Slave) | 10.10.30.10 (Master) | 3306 | Slave kết nối Master để đọc Binlog |
| BLOCK | any | DATA subnets | WAN (Internet) | any | **Chặn hoàn toàn** kết nối ra Internet — chống Data Exfiltration |
| BLOCK | any | DATA subnets | DMZ subnets | any | Database không được liên lạc ngược lên DMZ |
| BLOCK | any | any | any | any | Default Deny |

---

### USER (VLAN 40 — 10.10.40.0/24)
| Action | Protocol | Source | Destination | Port | Ghi chú |
|---|---|---|---|---|---|
| ALLOW | TCP/UDP | USER subnets | 10.10.99.10 (DC1) | 53 (DNS) | Phân giải tên miền nội bộ |
| ALLOW | TCP/UDP | USER subnets | 10.10.99.10 (DC1) | AD Services | Domain join, xác thực Kerberos |
| ALLOW | TCP | USER subnets | 10.10.10.10 (VIP Nginx) | 80, 443 | Nhân viên truy cập Web nội bộ qua Proxy |
| ALLOW | TCP | USER subnets | 10.10.20.10 (FILE-SRV) | 445 (SMB) | Truy cập File Server (DFS Namespace) |
| ALLOW | IPv4 \| RFC1918 | USER subnets | !RFC1918_Private | any | Truy cập Internet thông thường qua NAT |
| ALLOW | ICMP | USER subnets | any | — | Ping kiểm tra kết nối |
| BLOCK | any | USER subnets | DATA subnets | any | **User không được truy cập Database** |
| BLOCK | any | USER subnets | MGMT subnets | any | **User không được truy cập vùng quản trị** (trừ DNS/AD) |
| BLOCK | any | any | any | any | Default Deny |

---

## Ma trận Truy cập Tóm tắt

| Nguồn ↓ \ Đích → | WAN | DMZ | APP | DATA | MGMT | USER | VPN |
|---|---|---|---|---|---|---|---|
| **WAN** | — | 80/443 only | ✗ | ✗ | ✗ | ✗ | UDP/51820 |
| **DMZ** | ✗ | — | 80 (WEB-SRV) | ✗ | DNS only | ✗ | — |
| **APP** | ✗ | ✗ | — | 3306 | AD/DNS | ✗ | — |
| **DATA** | ✗ | ✗ | ✗ | 3306 (Replication) | ✗ | ✗ | — |
| **MGMT** | ✓ | ✓ | ✓ | ✓ | — | ✓ | — |
| **USER** | Internet NAT | 80/443 | 445 (SMB) | ✗ | DNS/AD only | — | — |
| **VPN** | — | 80/443 | 80/443/SSH | SSH | Full access | — | — |

> ✗ = BLOCK · ✓ = ALLOW · DNS only = chỉ port 53

---

## DHCP Relay

Vì DHCP Server (NW-SRV: `10.10.99.11`) nằm ở VLAN 99, pfSense cấu hình DHCP Relay Agent để forward broadcast từ các zone khác:

- **Downstream Interfaces:** DMZ, APP, DB, USER
- **Upstream Server:** `10.10.99.11` (NW-SRV)
- **Kết quả:** Client tại VLAN 40 nhận IP `10.10.40.x`, Gateway `10.10.40.1`, DNS `10.10.99.10`
