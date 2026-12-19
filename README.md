# Café POS — Phase 1

Windows PC (main device, data ကိုသိမ်းတဲ့စက်) + Android tablet တွေ (Wi-Fi နဲ့ ချိတ်) အတွက် စားသောက်ဆိုင် POS ဖြစ်ပါတယ်။
Code တစ်ခုတည်း (Flutter) ကနေ Android APK နဲ့ Windows setup.exe နှစ်မျိုးလုံး ထွက်ပါတယ်။

## Phase 1 မှာ ပါတာ
- ပထမဆုံးဖွင့်ရင် Setup: **Main device** (PC) / **Tablet** (pairing code နဲ့ ချိတ်)
- Staff PIN login (Admin / Cashier / Waiter ဆိုပြီး role အလိုက် ခွင့်ပြုချက်)
- Tables (area အလိုက် ခွဲကြည့်၊ ထိုင်ချိန်နဲ့ ငွေပမာဏ ပြ)၊ Takeaway
- Order: menu ရှာတာ၊ category၊ မှတ်ချက် (quick notes)၊ ဧည့်သည်အရေအတွက်၊ စားပွဲရွှေ့တာ၊ discount၊ bill ထုတ်တာ၊ order ဖျက်တာ
- Kitchen ticket: **အသစ်ထည့်တာနဲ့ ပြင်တာပဲ** ပို့ပါတယ်။ ပို့ပြီးသား item ကို ဖျက်ရင် "CANCEL" ticket ထွက်ပါတယ်
- Payment: Cash (keypad၊ quick cash၊ ပြန်အမ်းငွေ)၊ KBZPay / WavePay / AYA Pay / MMQR / Card (Admin မှာ ပြင်လို့ရ)
- Receipt print (Myanmar စာ မှန်ကန်စွာ ထွက်)၊ cash drawer ဖွင့်တာ၊ reprint
- Today: ရောင်းရငွေ၊ order အရေအတွက်၊ ပျမ်းမျှ bill၊ Gross profit (Admin)၊ ငွေချေနည်းအလိုက်၊ ရက်ပြောင်းကြည့်တာ
- Admin panel: Shop၊ Menu (ဈေးနှုန်း + ကုန်ကျစရိတ် → margin %)၊ Tables၊ Staff၊ Payments & tax၊ Printers၊ Devices၊ Backup

## Build (GitHub Actions)
1. GitHub မှာ **private** repo အသစ်တစ်ခု ဖန်တီးပြီး ဒီ folder ထဲက file အားလုံးကို upload / push လုပ်ပါ။
2. **Actions** tab → "Build & QA" run ပြီးတာကို စောင့်ပါ (၁၅–၂၅ မိနစ်လောက် ကြာပါတယ်)။
3. Run ထဲက **Artifacts** ကနေ download လုပ်ပါ:
   - `CafePOS-Windows` → `CafePOS-Setup.exe` (installer) နဲ့ portable zip
   - `CafePOS-Android` → `CafePOS.apk`
4. **QA (analyze + tests)** job အစိမ်းရောင် ✓ ဖြစ်ရပါမယ်။ အနီရောင်ဖြစ်ရင် log ကို ပို့ပေးပါ။

## Install
**Windows PC (main):** `CafePOS-Setup.exe` → Install ပါ။ Installer က Windows Firewall မှာ port 8686 ကို ဖွင့်ပေးပါတယ်။
ဖွင့်ပြီး **Main device** ကိုရွေး → ဆိုင်နာမည်နဲ့ Admin PIN ထည့်ပါ။

**Android tablet:** `CafePOS.apk` ကို install လုပ်ပါ ("Install unknown apps" ခွင့်ပြုဖို့ လိုပါမယ်)။
PC ပေါ်မှာ **Admin › Devices** ကိုဖွင့် → ပေါ်လာတဲ့ address (ဥပမာ `192.168.1.10`) နဲ့ pairing code ကို tablet မှာ ထည့်ပါ။

> Router မှာ PC ကို **fixed IP (DHCP reservation)** ပေးထားပါ။ မပေးထားရင် IP ပြောင်းသွားတဲ့အခါ tablet တွေ ချိတ်မရ ဖြစ်ပါမယ်။

## Printers
LAN / Wi-Fi ESC/POS printer (Xprinter, Rongta စတာတွေ) — **Admin › Printers** မှာ IP ထည့်ပြီး **Test** နှိပ်ပါ။
Print အားလုံးကို main PC ကနေ ထုတ်ပါတယ်။ ဒါကြောင့် tablet တွေမှာ printer ထည့်ဖို့ မလိုပါဘူး။
Myanmar စာကို ပုံအဖြစ် ပြောင်းပြီး print ထုတ်လို့ font ပြဿနာ မရှိပါဘူး။
USB printer ကို Phase 2 မှာ ထည့်ပါမယ်။

## Database နဲ့ Backup (ရေရှည်အတွက်)
- SQLite ကို **WAL mode** နဲ့သုံးထားလို့ မီးပျက်ရင်လည်း data မပျက်အောင် ကာကွယ်ပေးပါတယ်။ ငွေပမာဏတွေကို ကျပ် integer အနေနဲ့ပဲ သိမ်းပါတယ် (ဒသမ error မရှိပါ)။
- **Auto backup ကို ၁၂ နာရီတစ်ခါ** လုပ်ပြီး နောက်ဆုံး ၃၀ ခု (ပြင်လို့ရ) ကို သိမ်းထားပါတယ်။ App ဖွင့်ထားရင်းနဲ့ backup လုပ်လို့ရပါတယ် (`VACUUM INTO`)။
- **Second copy**: USB drive ဒါမှမဟုတ် Google Drive / OneDrive folder ကို ထည့်ထားရင် backup တစ်ခုချင်းစီကို အဲ့ဒီမှာပါ ကူးပေးပါတယ်။
- App ဖွင့်တိုင်း database ကို စစ်ပါတယ် (`quick_check`)။ ပြဿနာရှိရင် Admin › Backup မှာ ပြပါမယ်။
- **Restore** ကို main PC မှာပဲ လုပ်လို့ရပါတယ်။ Restore မလုပ်ခင် လက်ရှိ data ကို အလိုအလျောက် backup လုပ်ပါတယ်။
- Schema version ပါလို့ နောက် version တွေမှာ data မပျက်ဘဲ update လုပ်လို့ရပါတယ်။ ဖျက်လိုက်တဲ့ menu, table, staff တွေကို history အတွက် ဖျောက်ထားရုံပဲ လုပ်ပါတယ်။
- Data folder: `%APPDATA%\com.cafepos\cafe_pos\` (Admin › Backup မှာ path အပြည့်ကို ပြပါတယ်)

## Low-spec PC
Windows 10/11 64-bit, RAM 4GB ရှိရင် ရပါပြီ။ App က RAM ~80–150MB ပဲ သုံးပြီး CPU လည်း အနည်းဆုံးပဲ သုံးပါတယ်။ Browser နဲ့ Chromium မပါလို့ ပေါ့ပါတယ်။

## Phase 2 (နောက်တစ်ဆင့်)
Kitchen display, Stock, Expenses, Shift close, Profit report, Order history (စောင့်ချိန်), USB printer, customer display.
