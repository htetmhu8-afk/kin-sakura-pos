# QA Checklist — Phase 1

## A. Automatic QA (GitHub Actions → "QA (analyze + tests)")
| Test file | What it proves |
|---|---|
| `money_test` | Ks formatting, service/tax/discount/rounding, quick cash, time |
| `ops_test` | Login lock, dine-in flow, kitchen deltas + cancels, cash/QR payment, takeaway, role permissions, unique PIN, last admin, busy table, settings validation, soft delete, backup file valid |
| `server_test` | Tablet pairing, wrong key refused, sync over real HTTP, error messages, restore blocked from tablet, backup → restore → rotation |
| `escpos_test` | Printer bitmap, raster bands, cut, drawer, IP:port parsing |
| `widget_test` | Setup, login, tables, order, payment, all 8 admin pages render at **1280×800** and **960×600** with no overflow |
| `flutter analyze` | Type errors, unused code, lint |

## B. Manual test on real devices (PC + 2 tablets), ~30 min
**Setup**
- [ ] PC: Main device setup, sample menu on → Tables screen opens after PIN
- [ ] Tablet 1 & 2: pair with address + code → login works
- [ ] Wrong pairing code 5× → "Too many tries"

**Sync**
- [ ] Tablet 1 opens T-01, adds 3 items → PC and Tablet 2 show T-01 busy within 2 s
- [ ] Turn Wi-Fi off on Tablet 2 → red bar; on again → recovers by itself

**Order**
- [ ] Same item twice → one line, qty 2
- [ ] Note "အစပ်လျှော့" → shows on line and kitchen ticket
- [ ] Send kitchen → ticket prints; send again with no change → "Nothing new"
- [ ] Waiter removes a sent item → blocked; Cashier → CANCEL ticket prints
- [ ] Move T-01 → T-02 (busy table not offered)
- [ ] Back out of an empty takeaway → it disappears

**Payment**
- [ ] Cash 30,000 for 26,400 → change 3,600, receipt prints, drawer opens
- [ ] KBZPay → no change, receipt prints
- [ ] Two devices pay the same order at once → second one gets "already closed"

**Admin**
- [ ] Price change shows on tablets right away; old receipts keep the old price
- [ ] Add a waiter → waiter sees no Pay / Today / Admin
- [ ] Remove a logged-in staff → that device logs out

**Backup**
- [ ] Backup now → file listed; set second folder (USB) → copy appears there
- [ ] Restore an older backup → data returns, everyone logged out
- [ ] Pull the PC power during an order → restart → data intact, "Database OK"

**Low spec**
- [ ] On the 4 GB PC: Task Manager shows < 200 MB RAM and ~0% CPU when idle
