"""Builds /get-a-sensor/, its subpages and sitemap.xml.

Run from anywhere: python3 tools/build_sensors.py
Edit the data here, not the generated HTML. No dependencies.
"""
import html, json, re, pathlib
ROOT=pathlib.Path(__file__).resolve().parent.parent
CHECKED="December 2026"; MODIFIED="2026-12-31"
# brand, family, latest version on sale, wear, (w,h) mm or None, note, other versions, search aliases
U="Sale not confirmed"
R=[
("Abbott","Lingo","","14 days",(35,35),"","","libre"),
("Biolinq","Shine","","",None,U,"","patch"),
("Bionime","Rightest iFree","","10–14 days",(32,20),"","iFree2",""),
("Cofoe","CMCC01","","14 days",None,"","","可孚"),
("Dexcom","G7","G7 15 Day","15 days",(24,27),"","G6, G7 10 Day",""),
("Dexcom","ONE+","","10 days",(24,27),"","ONE","one plus"),
("Dexcom","Flex","","15 days",(24,27),"","",""),
("Dexcom","Stelo","","15 days",(24,27),"","",""),
("Dreisam","Dreisam CGM","","14 days",(22,22),U,"","xiaotian uni"),
("Eaglenos","Eaglenos CGM","","15 days",(29,22),U,"","belvix cgms365+ istayon"),
("Hippo Medical","Hippo H1","","14 days",(22,22),U,"",""),
("Huawei","Sense G1","","16 days",(21,21),"","","weigan 维感"),
("i-SENS","CareSens Air","","15 days",(35,19),"","","allycgm barozen fit isens"),
("Infinovo","Glunovo","D3","14 days",(24,24),U,"P3, i3",""),
("InnoMind","IM-LHW-001","","14 days",None,U,"","镜像"),
("IntelliGO","IntelliGO Free","","14 days",(22,20),U,"","infinovo"),
("Lepu Medical","Lepu CGM","","",None,U,"","乐普"),
("Medtrum","TouchCare","Nano","14 days",(28,18),"","S9, Slim","touch care"),
("MeiQi","RGMS","RGMS-III","15 days",(26,30),"","RGMS-II, RGMS-3O","sugasense 美奇"),
("MicroPort","AccuSense","","",None,U,"","妙感 微创"),
("MiniMed","Instinct","","15 days",(21,21),"","Instinct Go","medtronic abbott"),
("MiniMed","Simplera","Simplera Sync","6–7 days",(29,29),"","Guardian 4, Guardian 3, Simplera","medtronic"),
("Ottai","Ottai CGM","M8","14 days",(24,24),"","X1","欧态 seas"),
("Roche","Accu-Chek SmartGuide","","14 days",(33,33),"","","accuchek smart guide"),
("Senseonics","Eversense","Eversense 365","1 year",(18,4),"Implanted","Eversense E3",""),
("Sinocare","iCan","iCan i6","15 days",(23,23),"","iCan i3, iCan i7","glucomen ican menarini true vie 三诺"),
("Stomed","Stomed CGM","","15 days",None,U,"","司托迈"),
("Syai Health","Syai","Syai Ultra","14 days",(19,20),"","Syai Tag, Syai X1","cgms"),
("United Imaging","uCGM 100","","8–15.5 days",None,U,"","联影"),
("Zense","Zense CGM","","10 days",None,U,"","allez 赞思"),
]
SOON=[
("SIBIONICS","GS","GS3","14 days",(25,18),"GS1 first","GS1, GS1 Eco, GS1 Pro","sibionic cbio hematonix gs1-p2 硅基"),
("Yuwell","Anytime","Anytime 5","16 days",(23,23),"5P first","Anytime CT3, Anytime 4, Anytime 5P","at4 5pro 5 pro ct5 tracky goodflip fora connect poctech 鱼跃"),
("Abbott","FreeStyle Libre","Libre 3 Plus","15 days",(21,21),"Libre 2 first","Libre 2, Libre 2 Plus, Libre 3, Libre Select","free style gen1"),
]
e=html.escape
def puck(s):
    return f'<i class="puck" style="--w:{s[0]};--h:{s[1]}"></i>' if s else '<i class="puck unknown"></i>'
def slug(b,m):
    name=m if m.lower().startswith(b.lower().split()[0]) else b+" "+m
    return re.sub(r"[^a-z0-9]+","-",name.lower().replace("+","-plus")).strip("-")
def full(b,m): return m if m.lower().startswith(b.lower().split()[0]) else b+" "+m
PAGE={('Abbott','FreeStyle Libre'):'freestyle-libre',('Abbott','Lingo'):'stelo-vs-lingo',('Dexcom','Stelo'):'stelo-vs-lingo',('Dexcom','G7'):'dexcom',('Dexcom','ONE+'):'dexcom',('Dexcom','Flex'):'dexcom',('SIBIONICS','GS'):'sibionics',('Yuwell','Anytime'):'yuwell-anytime',('MiniMed','Instinct'):'minimed',('MiniMed','Simplera'):'minimed',('Senseonics','Eversense'):'eversense',('Roche','Accu-Chek SmartGuide'):'accu-chek-smartguide',('i-SENS','CareSens Air'):'caresens-air',('Sinocare','iCan'):'sinocare-ican',('Medtrum','TouchCare'):'medtrum-touchcare',('Syai Health','Syai'):'syai',('Ottai','Ottai CGM'):'ottai',('Huawei','Sense G1'):'huawei-sense-g1',('Bionime','Rightest iFree'):'rightest-ifree',('Hippo Medical','Hippo H1'):'hippo-h1',('Dreisam','Dreisam CGM'):'dreisam',('Eaglenos','Eaglenos CGM'):'eaglenos',('Infinovo','Glunovo'):'glunovo',('IntelliGO','IntelliGO Free'):'intelligo-free',('MeiQi','RGMS'):'meiqi-rgms'}
def link(b,m):
    return f'<a href="./{PAGE[b,m]}/">{e(m)}</a>' if (b,m) in PAGE else e(m)
def tile(r):
    b,m,l,d,s,n,o,a=r
    rows=[("latest",l and "Latest: "+l),("",d),("note",n),("older",o and "Also covers "+o)]
    meta=''.join(f'<span class="{c}">{e(x)}</span>' if c else f'<span>{e(x)}</span>' for c,x in rows if x)
    return f'''          <li id="{slug(b,m)}" data-find="{e(' '.join((b,m,l,o.replace(",",""),a)).lower())}"><span class="spot" aria-hidden="true">{puck(s)}</span><h3><span class="brand-name">{e(b)}</span> {link(b,m)}</h3> {meta}</li>'''
total=2+len(SOON)+len(R)
URL="https://openglucose.app/get-a-sensor/"
DESC=f"Compare {total} CGM sensors, including FreeStyle Libre, Dexcom, AiDEX and LinX. See wear times, the latest versions and which work with OpenGlucose."
TITLE=f"CGM sensors compared: {total} glucose monitors · OpenGlucose"
names=[("AiDEX","works"),("LinX","works")]+[(full(r[0],r[1]),slug(r[0],r[1])) for r in SOON+R]
ids=[i for _,i in names[2:]]; assert len(ids)==len(set(ids)),ids
LD=json.dumps({"@context":"https://schema.org","@graph":[
 {"@type":"CollectionPage","@id":URL,"url":URL,"name":TITLE,"description":DESC,"inLanguage":"en","dateModified":MODIFIED,
  "isPartOf":{"@type":"WebSite","name":"OpenGlucose","url":"https://openglucose.app/"},
  "about":{"@type":"Thing","name":"Continuous glucose monitor","sameAs":"https://en.wikipedia.org/wiki/Continuous_glucose_monitor"},
  "mainEntity":{"@type":"ItemList","numberOfItems":total,"itemListElement":[{"@type":"ListItem","position":n,"name":a,"url":URL+"#"+i} for n,(a,i) in enumerate(names,1)]}},
 {"@type":"BreadcrumbList","itemListElement":[{"@type":"ListItem","position":1,"name":"OpenGlucose","item":"https://openglucose.app/"},{"@type":"ListItem","position":2,"name":"CGM sensors","item":URL}]}
]},ensure_ascii=False).replace("<","\\u003c")
FAQ=[
("What is a CGM sensor?","A continuous glucose monitor (CGM) is a small sensor worn on the body. It measures glucose in the fluid under your skin every few minutes and sends the readings to a phone or receiver."),
("Which CGM sensors work with OpenGlucose?",'AiDEX and LinX, both made by MicroTech Medical. OpenGlucose shows their live readings and history. Some regional versions are untested.'),
("Does OpenGlucose work with FreeStyle Libre?","Not yet. FreeStyle Libre is coming soon, starting with Libre 2. Other versions, including Libre 3 and Libre 3 Plus, will take longer."),
("Does OpenGlucose work with Dexcom G7?","No. Dexcom G7, ONE+, Flex and Stelo are not supported yet."),
("Which CGM lasts the longest?","Eversense 365 lasts up to one year, but a clinician places it under the skin. Among the stick-on sensors listed here, Yuwell Anytime 5 and Huawei Sense G1 last longest, at up to 16 days. Most others last 14 or 15 days."),
("Can I buy a CGM without a prescription?","In the United States, Dexcom Stelo and Abbott Lingo are sold without a prescription. Neither is for people who use insulin. Rules differ in other countries. Neither works with OpenGlucose yet."),
("Is the Dexcom G6 discontinued?",'Dexcom <a href="https://provider.dexcom.com/switch-to-g7-15-day">stopped making the G6 on July 1, 2026</a>. Some shops may still have stock. The G7 replaces it.'),
]

# ---- Subpages -------------------------------------------------------------
# Version: wear, warm-up, reading interval (minutes), size mm, ages, transmitter.
# Source: Diabetotech Diabetes Technology Overview 2027 (December 2026).
AIO="Built in"
V={
"FreeStyle Libre 2":("14 days","1 hour",1,(35,35,5),"4 and over",AIO),
"FreeStyle Libre 2 Plus":("15 days","1 hour",1,(35,35,5),"2 and over",AIO),
"FreeStyle Libre 3":("14 days","1 hour",1,(21,21,3),"4 and over",AIO),
"FreeStyle Libre 3 Plus":("15 days","1 hour",1,(21,21,3),"2 and over",AIO),
"FreeStyle Libre Select":("15 days","1 hour",1,(35,35,5),"2 and over",AIO),
"Lingo":("14 days","1 hour",1,(35,35,5),"18 and over",AIO),
"Dexcom G7":("10 days","30 min",5,(24,27,5),"2 and over",AIO),
"Dexcom G7 15 Day":("15 days","1 hour",5,(24,27,5),"18 and over",AIO),
"Dexcom ONE+":("10 days","30 min",5,(24,27,5),"2 and over",AIO),
"Dexcom Flex":("15 days","30 min",5,(24,27,5),"18 and over",AIO),
"Dexcom Stelo":("15 days","30 min",5,(24,27,5),"2 and over",AIO),
"Instinct":("15 days","1 hour",1,(21,21,3),"2 and over in the EU, 7 and over in the US",AIO),
"Simplera":("7 days in the EU, 6 in the US","2 hours",5,(29,29,5),"2 and over in the EU, 18 and over in the US",AIO),
"Simplera Sync":("7 days in the EU, 6 in the US","2 hours",5,(29,29,5),"2 and over in the EU, 7 and over in the US",AIO),
"Guardian 4":("7 days","2 hours",5,(35,28,7),"2 and over in the EU, 7 and over in the US","Reused for 1 year"),
"Eversense 365":("1 year","24 hours",5,(18,4,4),"18 and over","Worn on top, recharged"),
"Accu-Chek SmartGuide":("14 days","1 hour",5,(33,33,6),"18 and over",AIO),
"CareSens Air":("15 days","30 min",5,(35,19,5),"18 and over",AIO),
"AiDEX":("14 days","1 hour",5,(35,21,9),"14 and over","Reused for 4 years"),
"LinX":("15 days","1 hour",1,(22,22,4),"2 and over",AIO),
"LinX S1":("15 days","1 hour",1,(33,20,5),"2 and over","Reused for 2 years"),
"TouchCare Nano":("14 days","30 min",2,(28,18,5),"2 and over","Reused for 1 year"),
"Medtrum S9":("10–14 days","30 min",2,(30,18,5),"2 and over","Reused for 1 year"),
"SIBIONICS GS1":("14 days","1 hour",5,(34,20,5),"3 and over",AIO),
"SIBIONICS GS1 Eco":("14 days","1 hour",5,(35,24,6),"18 and over in China","Reused for 18 months"),
"SIBIONICS GS3":("14 days","1 hour",5,(25,18,3),"3 and over",AIO),
"iCan i3":("15 days","2 hours",3,(32,32,6),"2 and over",AIO),
"iCan i6":("15 days","2 hours",3,(23,23,4),"2 and over",AIO),
"Syai Tag":("14 days","30 min",1,(24,24,4),"18 and over",AIO),
"Syai Ultra":("14 days","30 min",5,(19,20,4),"18 and over",AIO),
"Anytime CT3":("14 days","1 hour",3,(40,30,7),"14 and over","Reused for 2 years"),
"Anytime 4":("15 days","1 hour",3,(40,30,7),"18 and over","Reused for 2 years"),
"Anytime 5":("16 days","45 min",3,(23,23,4),"18 and over",AIO),
"Ottai M8":("14 days","30 min",5,(24,24,4),"18 and over",AIO),
"Huawei Sense G1":("16 days","30 min",1,(21,21,3),"18 and over",AIO),
"Rightest iFree":("10–14 days","2 hours",1,(32,20,4),"18 and over","Reused for 2 years"),
"Rightest iFree2":("15 days","1 hour",1,(25,18,4),"18 and over","Single use"),
"Hippo H1":("14 days","1 hour",3,(22,22,4),"3 and over",AIO),
"Dreisam CGM":("14 days","Not stated",3,(22,22,4),"18 and over",AIO),
"Eaglenos CGM":("15 days","Not stated",3,(29,22,4),"Not stated",AIO),
"Glunovo P3":("14 days","2 hours",3,(33,19,4),"2 and over","Reused for 3 years"),
"Glunovo D3":("14 days","1 hour",3,(24,24,4),"2 and over",AIO),
"IntelliGO Free":("14 days","30 min",1,(22,20,3),"Not stated",AIO),
"MeiQi RGMS-III":("15 days","1 hour",3,None,"18 and over","Reused for 1 year"),
}
# Newest version of each family with a confirmed shop, for the ranked guides.
CURRENT=["FreeStyle Libre 2 Plus","FreeStyle Libre 3 Plus","FreeStyle Libre Select","Lingo","Dexcom G7","Dexcom G7 15 Day","Dexcom ONE+","Dexcom Flex","Dexcom Stelo","Instinct","Simplera Sync","Eversense 365","Accu-Chek SmartGuide","CareSens Air","AiDEX","LinX","TouchCare Nano","SIBIONICS GS3","iCan i6","Syai Ultra","Anytime 5","Ottai M8","Huawei Sense G1"]
HOME={"Guardian":"minimed","Medtrum":"medtrum-touchcare","FreeStyle":"freestyle-libre","Lingo":"stelo-vs-lingo","Dexcom Stelo":"stelo-vs-lingo","Dexcom":"dexcom","Instinct":"minimed","Simplera":"minimed","Eversense":"eversense","Accu":"accu-chek-smartguide","CareSens":"caresens-air","AiDEX":"aidex","LinX":"linx","TouchCare":"medtrum-touchcare","SIBIONICS":"sibionics","iCan":"sinocare-ican","Syai":"syai","Anytime":"yuwell-anytime","Ottai":"ottai","Huawei":"huawei-sense-g1","Rightest":"rightest-ifree","Hippo":"hippo-h1","Dreisam":"dreisam","Eaglenos":"eaglenos","Glunovo":"glunovo","IntelliGO":"intelligo-free","MeiQi":"meiqi-rgms"}
def home(n): return next(v for k,v in HOME.items() if n.startswith(k))
def every(n): return "Every minute" if n==1 else f"Every {n} minutes"
def size(s): return f"{s[0]} × {s[1]} × {s[2]} mm" if s else "Not stated"
def table(label,heads,rows,wide=False):
    h="".join(f'<th scope="col">{x}</th>' for x in heads)
    b="\n".join("            <tr>"+f'<th scope="row">{r[0]}</th>'+"".join(f"<td>{x}</td>" for x in r[1:])+"</tr>" for r in rows)
    return f'''        <div class="scroll{' wide' if wide else ''}" role="region" aria-label="{e(label)}" tabindex="0"><table>
          <thead><tr>{h}</tr></thead>
          <tbody>
{b}
          </tbody>
        </table></div>'''
def specs(names):
    if len(names)>3:
        return table("Versions compared",["Version","Wear","Warm-up","Readings","Size","Ages"],[(n,V[n][0],V[n][1],every(V[n][2]),size(V[n][3]),V[n][4]) for n in names],True)
    rows=[("Wear time",0,str),("Warm-up",1,str),("Readings",2,every),("Size",3,size),("Ages",4,str),("Transmitter",5,str)]
    return table("Specifications",["Feature"]+names,[(l,)+tuple(f(V[n][i]) for n in names) for l,i,f in rows])
def hours(w):
    n=float(re.match(r"\d+",w)[0]); return n/60 if "min" in w else n
def days(w): return 365 if "year" in w else max(map(int,re.findall(r"\d+",w.split(" in ")[0])))
def ranked(key,heads,row,names):
    return table("Sensors in order",heads,[(f'<a href="../{home(n)}/">{n}</a>',)+tuple(row(n)) for n in sorted(names,key=lambda n:(key(n),n.lower()))])

NOPE="Not yet. OpenGlucose can’t read this sensor today."
OK,SOONS,NO="Works now","Coming soon","Not supported yet"
# slug: title, h1, description, status, answer, pictured versions, [(question, html answer)], related
P={}
def add(slug,title,h1,desc,status,answer,show,body,rel): P[slug]=dict(title=title,h1=h1,desc=desc,status=status,answer=answer,show=show,body=body,rel=rel)

add("freestyle-libre","FreeStyle Libre versions and app support","FreeStyle Libre","Does FreeStyle Libre work with OpenGlucose? See current support and compare Libre 2, Libre 3, both Plus versions and Libre Select.",SOONS,
"FreeStyle Libre support is in development, starting with Libre 2. OpenGlucose can’t show glucose from any Libre sensor yet.",
["FreeStyle Libre 2 Plus","FreeStyle Libre 3 Plus"],
[("FreeStyle Libre versions compared",specs(["FreeStyle Libre 2","FreeStyle Libre 2 Plus","FreeStyle Libre 3","FreeStyle Libre 3 Plus","FreeStyle Libre Select"])),
("What can OpenGlucose do with a Libre today?","<p>The app can notice that a nearby Bluetooth device may be a Libre. On Android phones with NFC, it can also recognize some early Libre 2 sensors when you tap them. Neither step shows glucose.</p>"),
("Are Libre 2 and Libre 3 discontinued?",'<p>In the United States, Abbott <a href="https://www.freestyleprovider.abbott/us-en/transition.html">replaced both with the Plus versions</a>. Other countries are switching at their own pace.</p>'),
("What is Libre Select?","<p>A 15-day Libre sensor sold in France, Germany and the Netherlands.</p>")],
["freestyle-libre-2-vs-3","dexcom-g7-vs-freestyle-libre-3-plus","aidex-vs-linx"])

add("dexcom","Dexcom G7, ONE+, Flex and Stelo compared","Dexcom","Compare Dexcom G7, G7 15 Day, ONE+, Flex and Stelo by wear time, warm-up and age, and check whether they work with OpenGlucose.",NO,
"OpenGlucose doesn’t read Dexcom sensors yet. That includes G6, G7, ONE+, Flex and Stelo.",
["Dexcom G7"],
[("Dexcom sensors compared",specs(["Dexcom G7","Dexcom G7 15 Day","Dexcom ONE+","Dexcom Flex","Dexcom Stelo"])+"\n        <p>Each one also has a 12-hour grace period after the wear time ends.</p>"),
("G7 or G7 15 Day?","<p>They are the same size. The 15 Day version lasts five days longer, but takes an hour to warm up instead of 30 minutes. In the United States it is only for adults. The 10-day G7 is for ages 2 and over.</p>"),
("What is the difference between G7 and ONE+?","<p>The sensor has the same size, wear time and warm-up. ONE+ doesn’t connect to insulin pumps and uses its own app.</p>"),
("Is there a Dexcom without a prescription?",'<p>In the United States, yes: Stelo. See <a href="../stelo-vs-lingo/">Stelo and Lingo compared</a>.</p>')],
["dexcom-g7-vs-freestyle-libre-3-plus","dexcom-g6-discontinued","stelo-vs-lingo"])

add("aidex","AiDEX sensor: specs, setup and where to buy","AiDEX","AiDEX works with OpenGlucose. See its wear time, warm-up and size, where to buy it in the UK and how to connect it to your phone or Mac.",OK,
"OpenGlucose shows live readings and history from AiDEX over Bluetooth, on Android, iPhone, iPad and Apple Silicon Macs.",
["AiDEX"],
[("AiDEX specifications",specs(["AiDEX"])),
("Where can I buy AiDEX?",'<p>In the UK, <a href="https://www.glucorx.co.uk/glucorx-aidex/">GlucoRx sells a starter kit</a> with the transmitter and two sensors. Check <a href="https://www.glucorx.co.uk/shop/glucorx-aidex-sensor/">replacement sensor stock</a> before you buy. Elsewhere, <a href="https://microtechmd.com/support/contact-us">ask MicroTech Medical</a> for a local seller.</p>'),
("Is AiDEX the same as AiDEX X?",'<p>No. AiDEX has a separate transmitter that you reuse. AiDEX X is a smaller, one-piece sensor, sold in many countries as <a href="../linx/">LinX</a>.</p>'),
("Does every AiDEX work?","<p>Support can vary by region and firmware, and some versions are untested. Ask the seller which model you will get.</p>")],
["aidex-vs-linx","linx","longest-lasting-cgm"])

add("linx","LinX sensor (AiDEX X): specs and where to buy","LinX","LinX, also sold as AiDEX X, works with OpenGlucose. See its size, wear time and warm-up, where to buy it and what to know about LinX S1.",OK,
"OpenGlucose shows live readings and history from LinX over Bluetooth, on Android, iPhone, iPad and Apple Silicon Macs.",
["LinX"],
[("LinX specifications",specs(["LinX","LinX S1"])),
("Where can I buy LinX?",'<p>Try <a href="https://glucotrack.eu/products/linx-cgm-szenzor">GluX in selected European countries</a> or <a href="https://www.linxcgm.co.za/">Homemed in South Africa</a>. Elsewhere, <a href="https://microtechmd.com/support/contact-us">ask MicroTech Medical</a> for a local seller.</p>'),
("What other names is LinX sold under?","<p>AiDEX X, BUZUD CGM, BeatO CGM, Vixxa 2, DiaExpert Sensor 2, Evocheck Premium and Wellion LinX. We haven’t tested every rebranded version with OpenGlucose.</p>"),
("Does LinX S1 work?","<p>We don’t know yet. LinX S1 is a newer design with a reusable transmitter, and it is untested. Choose the standard one-piece LinX.</p>")],
["aidex-vs-linx","aidex","smallest-cgm"])

add("sibionics","SIBIONICS GS1 and GS3 compared","SIBIONICS GS1 and GS3","Compare SIBIONICS GS1, GS1 Eco and GS3 by size, wear time and warm-up, and see when they are coming to OpenGlucose.",SOONS,
"SIBIONICS support is in development, starting with GS1. OpenGlucose can’t show glucose from these sensors yet.",
["SIBIONICS GS1","SIBIONICS GS3"],
[("GS1, GS1 Eco and GS3 compared",specs(["SIBIONICS GS1","SIBIONICS GS1 Eco","SIBIONICS GS3"])),
("What is the difference between GS1 and GS3?","<p>Size. Both last 14 days, warm up in an hour and read every five minutes. GS3 is 25 × 18 mm and 3 mm thick. GS1 is 34 × 20 mm and 5 mm thick.</p>"),
("What can OpenGlucose do with them today?","<p>The app can find a SIBIONICS sensor and run a short connection check. The check may name the model. It doesn’t show or save glucose.</p>"),
("Do they need a transmitter?","<p>GS1 and GS3 are one piece. GS1 Eco uses a separate transmitter that lasts 18 months.</p>")],
["smallest-cgm","yuwell-anytime","aidex-vs-linx"])

add("yuwell-anytime","Yuwell Anytime CT3, 4 and 5 compared","Yuwell Anytime","Compare the Yuwell Anytime CT3, Anytime 4 and 16-day Anytime 5 sensors, and see when they are coming to OpenGlucose.",SOONS,
"Anytime support is in development, starting with the 5P. OpenGlucose can’t show glucose from these sensors yet.",
["Anytime CT3","Anytime 5"],
[("Anytime versions compared",specs(["Anytime CT3","Anytime 4","Anytime 5"])),
("What changed in Anytime 5?","<p>It is much smaller and comes in one piece. CT3 and Anytime 4 use a separate transmitter that you recharge. Anytime 5 also lasts longest, at up to 16 days, and warms up in 45 minutes.</p>"),
("What other names is Anytime sold under?","<p>CT3 is also sold as Tracky CGM, Goodflip CGM and FORA Connect CGM. Anytime 4 is also sold as FORA Connect 21.</p>")],
["longest-lasting-cgm","sibionics","smallest-cgm"])

add("minimed","MiniMed sensors: Instinct, Simplera, Guardian 4","MiniMed sensors","Compare MiniMed (Medtronic) Instinct, Simplera, Simplera Sync and Guardian 4 sensors by wear time, warm-up, size and pump.",NO,
"OpenGlucose doesn’t read MiniMed or Medtronic sensors yet.",
["Instinct","Simplera Sync","Guardian 4"],
[("MiniMed sensors compared",specs(["Instinct","Simplera","Simplera Sync","Guardian 4"])),
("Which MiniMed sensor works with which pump?","<p>Instinct and Simplera Sync work with the MiniMed 780G and MiniMed Flex pumps. Guardian 4 works with the 780G. Simplera is for use on its own or with the InPen smart insulin pen.</p>"),
("Is Instinct a FreeStyle Libre?","<p>Abbott makes Instinct for MiniMed. It has the same 21 mm size and 15-day wear time as FreeStyle Libre 3 Plus, but it is a separate product with its own apps.</p>"),
("Is MiniMed the same as Medtronic?","<p>MiniMed was Medtronic’s diabetes business. It became a separate company in March 2026.</p>")],
["freestyle-libre","longest-lasting-cgm","cgm-warm-up-time"])

add("eversense","Eversense 365: the one-year implantable CGM","Eversense 365","Eversense 365 lasts up to one year under the skin. See how it is inserted, how often it needs calibration and how it differs from other CGMs.",NO,
"OpenGlucose doesn’t read Eversense yet.",
[],
[("Eversense 365 specifications",specs(["Eversense 365"])),
("How is Eversense inserted?",'<p>A trained healthcare provider makes a small cut in your upper arm and <a href="https://www.eversensecgm.com/">places the sensor under the skin</a>. They also remove it. The sensor is 18 mm long and 4 mm across.</p>'),
("Do I still wear something on my arm?","<p>Yes. A rechargeable transmitter, 38 × 48 mm, sits on the skin above the sensor.</p>"),
("Does Eversense need fingersticks?","<p>Yes. You calibrate it with fingersticks daily for the first 13 days, then once a week.</p>")],
["longest-lasting-cgm","what-is-a-cgm","cgm-warm-up-time"])

add("accu-chek-smartguide","Accu-Chek SmartGuide CGM: wear time and size","Accu-Chek SmartGuide","See the wear time, warm-up, size and calibration needs of Roche’s Accu-Chek SmartGuide CGM, and whether it works with OpenGlucose.",NO,NOPE,
["Accu-Chek SmartGuide"],
[("SmartGuide specifications",specs(["Accu-Chek SmartGuide"])),
("Does SmartGuide need calibration?","<p>Yes. It needs two fingerstick calibrations on the first day.</p>"),
("Is it available everywhere?","<p>No. It has European approval and is sold in selected countries. We found no approval for the United States.</p>")],
["longest-lasting-cgm","freestyle-libre","dexcom"])

add("caresens-air","CareSens Air CGM: wear time, size and app","CareSens Air","CareSens Air by i-SENS lasts 15 days and warms up in 30 minutes. See its size and other brand names, and whether it works with OpenGlucose.",NO,NOPE,
["CareSens Air"],
[("CareSens Air specifications",specs(["CareSens Air"])),
("What other names is it sold under?","<p>ALLYcgm and Barozen Fit.</p>"),
("Is there a CareSens Air 2?","<p>Not in shops yet. i-SENS plans a version that lasts 18 days.</p>")],
["cgm-warm-up-time","longest-lasting-cgm","accu-chek-smartguide"])

add("sinocare-ican","Sinocare iCan i3 and i6 (GlucoMen iCan)","Sinocare iCan","Compare the Sinocare iCan i3, sold in Europe as GlucoMen iCan, with the smaller iCan i6. See wear time, warm-up and app support.",NO,NOPE,
["iCan i3","iCan i6"],
[("iCan i3 and i6 compared",specs(["iCan i3","iCan i6"])+"\n        <p>Some markets list a 30-minute warm-up for i6.</p>"),
("Is GlucoMen iCan the same sensor?","<p>GlucoMen iCan is the European name for iCan i3, sold by Menarini.</p>"),
("What changed in iCan i6?","<p>It is smaller and thinner. The wear time stays at 15 days.</p>")],
["smallest-cgm","longest-lasting-cgm","yuwell-anytime"])

add("medtrum-touchcare","Medtrum TouchCare Nano and S9 CGM compared","Medtrum TouchCare","Compare Medtrum’s TouchCare Nano and S9 glucose sensors by size, wear time and pump use, and check OpenGlucose support.",NO,NOPE,
["TouchCare Nano","Medtrum S9"],
[("TouchCare Nano and S9 compared",specs(["TouchCare Nano","Medtrum S9"])),
("Which one works with the Medtrum pump?","<p>TouchCare Nano works on its own or with the TouchCare Nano pump. S9 is only for use on its own.</p>"),
("Do I throw the transmitter away?","<p>No. You recharge it between sensors and use it for about a year.</p>")],
["cgm-warm-up-time","smallest-cgm","minimed"])

add("syai","Syai Tag and Syai Ultra CGM compared","Syai Tag and Syai Ultra","Compare the Syai Tag and Syai Ultra 14-day glucose sensors by size, warm-up and reading interval, and check OpenGlucose support.",NO,NOPE,
["Syai Tag","Syai Ultra"],
[("Syai Tag and Ultra compared",specs(["Syai Tag","Syai Ultra"])),
("What is the difference?","<p>Ultra is smaller and warns you before glucose goes low or high. Tag takes a reading every minute. Ultra takes one every five minutes.</p>"),
("Where is Syai sold?","<p>We found shops in the UK, Malaysia, Saudi Arabia and Qatar. Check which version you will get.</p>")],
["smallest-cgm","cgm-warm-up-time","ottai"])

add("ottai","Ottai M8 CGM: wear time, size and countries","Ottai M8","Ottai M8 is a 14-day glucose sensor with a 30-minute warm-up. See its size, where it is sold and whether it works with OpenGlucose.",NO,NOPE,
["Ottai M8"],
[("Ottai M8 specifications",specs(["Ottai M8"])),
("Where is Ottai sold?","<p>In China, and in other countries including Thailand, Malaysia and Australia.</p>"),
("Does Ottai need fingersticks?","<p>Not for calibration. If your symptoms don’t match a reading, follow the maker’s instructions.</p>")],
["syai","huawei-sense-g1","sibionics"])

add("huawei-sense-g1","Huawei Sense G1 (维感 G1) glucose monitor","Huawei Sense G1","Huawei’s first CGM lasts up to 16 days and went on sale in China in December 2026. See its price, size, warm-up and app support.",NO,NOPE,
["Huawei Sense G1"],
[("Huawei Sense G1 specifications",specs(["Huawei Sense G1"])),
("How much does it cost?",'<p>The list price in China is ¥329 for one sensor. It <a href="https://news.qq.com/rain/a/20261211A05V2H00">launched at ¥299 on December 11, 2026</a>.</p>'),
("Can I buy it outside China?","<p>We found no sales outside China. It has Chinese medical approval only.</p>"),
("Does it work with Huawei watches?","<p>Yes. It uses the Huawei Health app and can send readings straight to Huawei watches.</p>")],
["longest-lasting-cgm","smallest-cgm","ottai"])

add("rightest-ifree","Rightest iFree and iFree2 CGM compared","Rightest iFree","Compare Bionime’s Rightest iFree and iFree2 glucose sensors by wear time, warm-up and size, and check OpenGlucose support.",NO,NOPE,
["Rightest iFree","Rightest iFree2"],
[("iFree and iFree2 compared",specs(["Rightest iFree","Rightest iFree2"])+"\n        <p>Sources disagree on iFree’s wear time, so we show both numbers.</p>"),
("What is different about iFree2?","<p>It lasts up to 15 days and warms up in an hour instead of two. Calibration is optional. The first iFree needs a fingerstick calibration every day.</p>"),
("Can I buy iFree2?","<p>It received European approval in 2026, but we couldn’t confirm a shop that sells it.</p>")],
["smallest-cgm","cgm-warm-up-time","longest-lasting-cgm"])

add("hippo-h1","Hippo H1 CGM: wear time, size and warm-up","Hippo H1","Hippo H1 is a 14-day glucose sensor, 22 mm across. See its warm-up, reading interval and minimum age, and OpenGlucose support.",NO,NOPE,
["Hippo H1"],
[("Hippo H1 specifications",specs(["Hippo H1"])),
("Who makes it?","<p>Hippo Medical, a company in Singapore.</p>"),
("Does it need calibration?","<p>No. It is calibrated in the factory.</p>")],
["syai","ottai","smallest-cgm"])

add("dreisam","Dreisam CGM: wear time, size and versions","Dreisam CGM","Dreisam is a 14-day glucose sensor from China, 22 mm across. See its size, reading interval and versions, and OpenGlucose support.",NO,NOPE,
["Dreisam CGM"],
[("Dreisam specifications",specs(["Dreisam CGM"])),
("Which versions are there?","<p>Dreisam lists D, L and S series and Pro versions. In China it is sold as Xiaotian uni.</p>")],
["hippo-h1","sibionics","smallest-cgm"])

add("eaglenos","Eaglenos CGM (Belvix CGMs365+) specs","Eaglenos CGM","Eaglenos makes a 15-day glucose sensor, introduced in India as Belvix CGMs365+. See its size and reading interval, and app support.",NO,NOPE,
["Eaglenos CGM"],
[("Eaglenos specifications",specs(["Eaglenos CGM"])),
("Is Belvix CGMs365+ the same sensor?","<p>It uses Eaglenos technology. Belvix Diagnostics introduced it in Mumbai in 2026. We couldn’t confirm where it is on sale.</p>")],
["longest-lasting-cgm","linx","sinocare-ican"])

add("glunovo","Glunovo P3 and D3 CGM compared","Glunovo P3 and D3","Compare the Infinovo Glunovo P3 and D3 glucose sensors by size, warm-up and transmitter, and check OpenGlucose support.",NO,NOPE,
["Glunovo P3","Glunovo D3"],
[("P3 and D3 compared",specs(["Glunovo P3","Glunovo D3"])),
("What is the difference?","<p>D3 comes in one piece and warms up in an hour. P3 needs two hours and uses a transmitter that you recharge between sensors.</p>")],
["intelligo-free","medtrum-touchcare","cgm-warm-up-time"])

add("intelligo-free","IntelliGO Free CGM: size, wear and warm-up","IntelliGO Free","IntelliGO Free is a small 14-day glucose sensor with a 30-minute warm-up. See its size and what is still unconfirmed about it.",NO,NOPE,
["IntelliGO Free"],
[("IntelliGO Free specifications",specs(["IntelliGO Free"])),
("Who makes it?","<p>IntelliGO is a Dutch company in the Infinovo group, which also makes Glunovo. The original maker of this sensor isn’t confirmed, and neither is its European approval.</p>")],
["glunovo","smallest-cgm","cgm-warm-up-time"])

add("meiqi-rgms","MeiQi RGMS-III CGM: wear time and transmitter","MeiQi RGMS","MeiQi’s RGMS-III is a 15-day glucose sensor sold in China with a reusable transmitter. See its specifications and app support.",NO,NOPE,
["MeiQi RGMS-III"],
[("RGMS-III specifications",specs(["MeiQi RGMS-III"])),
("Does it need calibration?","<p>Yes, with a fingerstick every day.</p>"),
("Are there other versions?","<p>Yes, RGMS-II and RGMS-3O. We couldn’t confirm shops for either.</p>")],
["ottai","sibionics","longest-lasting-cgm"])

# Guides
add("what-is-a-cgm","What is a CGM and how does it work?","What is a CGM?","A CGM is a small wearable sensor that tracks glucose day and night. Learn how it works, how long it lasts and how it differs from a fingerstick.","",
"A continuous glucose monitor (CGM) is a small sensor you wear, usually on your arm. It estimates your glucose every few minutes and sends the result to a phone or receiver.",
[],
[("How does a CGM work?",'<p>A thin sensor sits just under the skin. It <a href="https://www.niddk.nih.gov/health-information/diabetes/overview/managing-diabetes/continuous-glucose-monitoring">measures glucose in the fluid between your cells</a>. A transmitter sends each reading without wires to an app, a receiver or an insulin pump.</p>'),
("How is it different from a fingerstick?","<p>A fingerstick gives one blood reading at one moment. A CGM gives a line of readings, so you can see which way glucose is moving. Its readings come from fluid under the skin, so they can differ from blood.</p>"),
("How long does a CGM last?",'<p>Most stick-on sensors last 10 to 16 days. One implanted sensor lasts a year. See <a href="../longest-lasting-cgm/">the full order</a>.</p>'),
("Do all CGMs work with every app?",'<p>No. Each maker has its own app, and other apps support only some sensors. OpenGlucose reads <a href="../aidex/">AiDEX</a> and <a href="../linx/">LinX</a> today.</p>')],
["cgm-without-prescription","longest-lasting-cgm","aidex-vs-linx"])

add("cgm-without-prescription","CGM without a prescription: what you can buy","Can you buy a CGM without a prescription?","In the US, Stelo and Lingo are sold without a prescription. See who they are for, how they compare and what to check in other countries.","",
"In the United States, yes. Dexcom Stelo and Abbott Lingo are both sold over the counter, and neither is for people who use insulin.",
["Dexcom Stelo","Lingo"],
[("Stelo and Lingo at a glance",specs(["Dexcom Stelo","Lingo"])),
("Who can use Stelo?",'<p>The FDA cleared Stelo for <a href="https://www.fda.gov/news-events/press-announcements/fda-clears-first-over-counter-continuous-glucose-monitor-children">people aged 2 and over who don’t use insulin</a>. It isn’t for people on dialysis or with problem low glucose.</p>'),
("Who can use Lingo?",'<p>Lingo is for <a href="https://www.hellolingo.com/">adults who don’t use insulin</a>. It is a wellness product and isn’t meant for diabetes.</p>'),
("What about Biolinq Shine?","<p>The FDA cleared this skin patch for sale without a prescription in September 2026. We couldn’t confirm that shops have it yet.</p>"),
("What about other countries?","<p>Rules differ. Many European and Asian shops sell some CGMs directly. Check with a local pharmacy.</p>")],
["stelo-vs-lingo","what-is-a-cgm","aidex-vs-linx"])

add("longest-lasting-cgm","Longest-lasting CGM sensors, ranked by days","Which CGM lasts the longest?","Eversense 365 lasts a year. Among stick-on CGMs, Yuwell Anytime 5 and Huawei Sense G1 lead at 16 days. See 23 sensors in order.","",
"Eversense 365 lasts up to one year, but it is implanted. Among stick-on sensors, Yuwell Anytime 5 and Huawei Sense G1 last longest, at up to 16 days.",
[],
[("Sensors by wear time",ranked(lambda n:-days(V[n][0]),["Sensor","Wear time","Transmitter"],lambda n:(V[n][0],V[n][5]),CURRENT)),
("Will a sensor always last that long?","<p>Not always. These are the longest times the makers state. Sensors can fall off or stop early.</p>"),
("Is a longer-lasting sensor coming?","<p>Teljane has shown Instara-G1, which is designed for 21 days. It isn’t on sale yet.</p>")],
["smallest-cgm","cgm-warm-up-time","eversense"])

add("smallest-cgm","Smallest CGM sensors, ranked by size","What is the smallest CGM?","Syai Ultra has the smallest footprint, at 19 × 20 mm. FreeStyle Libre 3 Plus is thinner. Compare the size of 22 glucose sensors.","",
"By length and width, Syai Ultra is the smallest we list, at 19 × 20 mm. FreeStyle Libre 3 Plus, Instinct and Huawei Sense G1 are close, and thinner at 3 mm.",
["Syai Ultra","FreeStyle Libre 3 Plus","SIBIONICS GS3","LinX","Dexcom G7","FreeStyle Libre 2 Plus"],
[("Sensors by size",ranked(lambda n:V[n][3][0]*V[n][3][1],["Sensor","Size","Wear time"],lambda n:(size(V[n][3]),V[n][0]),[n for n in CURRENT if n!="Eversense 365"])+"\n        <p>The order uses length × width. Thickness is the last number.</p>"),
("Why isn’t Eversense in the list?",'<p>Its sensor is under the skin, and you wear a larger transmitter on top. See <a href="../eversense/">Eversense 365</a>.</p>')],
["longest-lasting-cgm","freestyle-libre","linx"])

add("cgm-warm-up-time","CGM warm-up times compared, from 30 minutes","CGM warm-up times","How long before a new CGM shows readings? Compare the warm-up times of 23 sensors, from 30 minutes for Dexcom G7 to 24 hours.","",
"Most new sensors need 30 minutes to two hours before the first reading. Eversense 365 needs 24 hours, but only once a year.",
[],
[("Sensors by warm-up time",ranked(lambda n:hours(V[n][1]),["Sensor","Warm-up","Wear time"],lambda n:(V[n][1],V[n][0]),CURRENT)),
("What is a warm-up?","<p>It is the time a new sensor needs to settle under the skin. The app shows no readings until it ends.</p>")],
["longest-lasting-cgm","dexcom","smallest-cgm"])

add("dexcom-g7-vs-freestyle-libre-3-plus","Dexcom G7 vs FreeStyle Libre 3 Plus","Dexcom G7 or FreeStyle Libre 3 Plus?","Dexcom G7 vs FreeStyle Libre 3 Plus: compare wear time, warm-up, size, reading interval and ages, side by side.","",
"Libre 3 Plus is smaller and reads every minute. The standard G7 warms up faster but lasts 10 days instead of 15.",
["Dexcom G7","FreeStyle Libre 3 Plus"],
[("Side by side",specs(["Dexcom G7","Dexcom G7 15 Day","FreeStyle Libre 3 Plus"])),
("Where can I wear them?","<p>Both go on the back of the upper arm. In the EU, G7 can also go on the abdomen. Children aged 2 to 6 can wear G7 on the upper buttocks.</p>"),
("Can I calibrate them?","<p>G7 lets you add a fingerstick calibration if you want to. Libre 3 Plus doesn’t.</p>"),
("Do they work with OpenGlucose?",'<p>Not yet. <a href="../freestyle-libre/">FreeStyle Libre</a> is coming soon, starting with Libre 2. Dexcom isn’t supported.</p>')],
["freestyle-libre","dexcom","freestyle-libre-2-vs-3"])

add("freestyle-libre-2-vs-3","FreeStyle Libre 2 Plus vs Libre 3 Plus","FreeStyle Libre 2 or Libre 3?","FreeStyle Libre 2 vs Libre 3: the main difference is size. Compare the Plus versions and see what happened to the originals.","",
"The main difference is size. Libre 3 is 21 mm across and 3 mm thick. Libre 2 is 35 mm across and 5 mm thick. The Plus versions of both last 15 days.",
["FreeStyle Libre 2 Plus","FreeStyle Libre 3 Plus"],
[("Side by side",specs(["FreeStyle Libre 2 Plus","FreeStyle Libre 3 Plus"])),
("What did Plus change?","<p>One more day of wear, 15 instead of 14, and a lower minimum age, 2 instead of 4. The size stayed the same.</p>"),
("Do I need to scan them?","<p>Libre 3 sends readings to the app by itself. With Libre 2, that depends on your country. In some, you scan the sensor with your phone.</p>"),
("Which one will work with OpenGlucose first?",'<p>Libre 2. We are starting with early versions on Android. See <a href="../freestyle-libre/">FreeStyle Libre support</a>.</p>')],
["freestyle-libre","dexcom-g7-vs-freestyle-libre-3-plus","smallest-cgm"])

add("stelo-vs-lingo","Stelo vs Lingo: over-the-counter CGMs compared","Stelo or Lingo?","Stelo vs Lingo: compare wear time, warm-up, size, ages and who each over-the-counter glucose sensor is for.","",
"Stelo lasts a day longer, warms up faster and is cleared for more people. Lingo reads every minute and is a wellness product for adults.",
["Dexcom Stelo","Lingo"],
[("Side by side",specs(["Dexcom Stelo","Lingo"])),
("Can I use them if I have diabetes?","<p>Stelo can be used by people with diabetes who don’t use insulin. Lingo isn’t meant for diabetes. Ask your care team if you aren’t sure.</p>"),
("What does Lingo show?","<p>Lingo only shows glucose from 55 to 200 mg/dL (3 to 11 mmol/L).</p>"),
("How much does Lingo cost?",'<p>In the United States, the two-sensor plan <a href="https://www.hellolingo.com/">renews at $84 every four weeks</a>, as of December 2026.</p>'),
("Do they work with OpenGlucose?",'<p>Not yet. OpenGlucose reads <a href="../aidex/">AiDEX</a> and <a href="../linx/">LinX</a> today.</p>')],
["cgm-without-prescription","dexcom","freestyle-libre"])

add("aidex-vs-linx","AiDEX vs LinX: which CGM for OpenGlucose?","AiDEX or LinX?","AiDEX and LinX both work with OpenGlucose. Compare size, wear time, transmitter and where to buy each one.",OK,
"Both work with OpenGlucose. LinX is smaller, lasts a day longer and comes in one piece. AiDEX uses a transmitter that you keep and reuse.",
["AiDEX","LinX"],
[("Side by side",specs(["AiDEX","LinX"])),
("Which one should I get?","<p>Start with what you can buy where you live. We link to AiDEX in the UK, and to LinX in Europe and South Africa. If you can get both, LinX has fewer parts and a lower minimum age.</p>"),
("Who makes them?","<p>MicroTech Medical makes both. LinX is the international name for AiDEX X.</p>"),
("How do I connect one?",'<p>Open OpenGlucose, turn on Bluetooth and select <strong>Find my sensor</strong>. The <a href="../../get-started/#connect">setup guide</a> covers each step.</p>')],
["aidex","linx","smallest-cgm"])

add("dexcom-g6-discontinued","Dexcom G6 discontinued: dates and what’s next","Is the Dexcom G6 discontinued?","Dexcom stopped making the G6 on July 1, 2026. See what that means for supply and compare the G7 sensors that replace it.","",
"Yes. Dexcom stopped making the G6 on July 1, 2026. Some shops may still have stock.",
["Dexcom G7"],
[("When did G6 production end?",'<p>Dexcom says the G6 is <a href="https://provider.dexcom.com/switch-to-g7-15-day">no longer manufactured from July 1, 2026</a>, and that it can’t guarantee supply after that date. The timing in shops can differ by country.</p>'),
("What replaces the G6?",specs(["Dexcom G7","Dexcom G7 15 Day"])),
("What is different about the G7?","<p>G6 has a separate transmitter. G7 is one piece. Both have a 10-day version, and G7 also comes in a 15-day version for adults.</p>"),
("What if I use an insulin pump?","<p>Check that your pump works with G7 before you switch. Ask the pump maker or your care team.</p>")],
["dexcom","dexcom-g7-vs-freestyle-libre-3-plus","freestyle-libre"])

STATUS={"freestyle-libre":SOONS,"sibionics":SOONS,"yuwell-anytime":SOONS,"aidex":OK,"linx":OK}
def state(n):
    h=home(n); w=f'<a href="../{h}/">{n}</a>'
    return {OK:f"{w} works now.",SOONS:f"{w} is coming soon.",NO:f"{w} isn’t supported yet."}[STATUS.get(h,NO)]
def versus(a,b):
    A,B=V[a],V[b]; da,db=days(A[0]),days(B[0]); ha,hb=hours(A[1]),hours(B[1]); sa,sb=A[3][0]*A[3][1],B[3][0]*B[3][1]
    implant="Eversense 365" in (a,b)
    say=lambda n: "one year" if n==365 else f"{n} days"
    warm=lambda x: x.replace("30 min","30 minutes").replace("45 min","45 minutes")
    last=(f"{a} and {b} both last up to {say(da)}." if da==db else f"{a if da>db else b} lasts longer, up to {say(max(da,db))} instead of {say(min(da,db))}.")
    warmup=(f"Both warm up in {warm(A[1])}." if ha==hb else f"{a if ha<hb else b} warms up faster, in {warm(A[1] if ha<hb else B[1])} instead of {warm(B[1] if ha<hb else A[1])}.")
    if implant: small=f"{a if b=='Eversense 365' else b} sticks to your skin. Eversense 365 is implanted, and you wear a larger transmitter on top."
    elif abs(sa-sb)<15: small="They are almost the same size."
    else: small=f"{a if sa<sb else b} is smaller."
    iv=(f"Both take a reading {every(A[2]).lower()}." if A[2]==B[2] else f"{a if A[2]<B[2] else b} reads more often, {every(min(A[2],B[2])).lower()} instead of {every(max(A[2],B[2])).lower()}.")
    tx="Both come in one piece." if A[5]==B[5]==AIO else " ".join(f"{n} comes in one piece." if v[5]==AIO else (f"{n} uses a transmitter you wear on top and recharge." if n=="Eversense 365" else f"{n} uses a separate transmitter, {v[5].lower()}.") for n,v in ((a,A),(b,B)))
    add(slug(a,a)+"-vs-"+slug(b,b),f"{a} vs {b}",f"{a} vs {b}",f"Compare {a} and {b} by wear time, warm-up, size and reading interval, and see which one works with OpenGlucose.","",
    f"{last} {small}",[a,b] if not implant else [a if b=="Eversense 365" else b],
    [("Side by side",specs([a,b])),("Which one lasts longer?",f"<p>{last} {warmup}</p>"),("Which one is smaller?",f"<p>{small} {tx}</p>"),("Which one reads more often?",f"<p>{iv} The app may not show every reading straight away.</p>"),("Do they work with OpenGlucose?",f"<p>{state(a)} {state(b)}</p>")],
    list(dict.fromkeys([home(a),home(b)]))+["compare"])
    COMPARED.append(list(P)[-1])
COMPARED=["aidex-vs-linx","dexcom-g7-vs-freestyle-libre-3-plus","freestyle-libre-2-vs-3","stelo-vs-lingo"]
L3,G7="FreeStyle Libre 3 Plus","Dexcom G7"
for a,b in [("LinX",L3),("LinX",G7),("AiDEX",L3),("AiDEX",G7),("LinX","SIBIONICS GS3"),("LinX","Anytime 5"),("LinX","iCan i6"),("LinX","Ottai M8"),("LinX","Syai Ultra"),("LinX","CareSens Air"),
 (L3,"Dexcom Stelo"),(L3,"Instinct"),(L3,"Simplera Sync"),(L3,"Eversense 365"),(L3,"Accu-Chek SmartGuide"),(L3,"CareSens Air"),(L3,"SIBIONICS GS3"),(L3,"Anytime 5"),(L3,"iCan i6"),(L3,"Lingo"),
 (G7,"Dexcom ONE+"),(G7,"Dexcom Stelo"),(G7,"Simplera Sync"),(G7,"Guardian 4"),(G7,"Eversense 365"),(G7,"Accu-Chek SmartGuide"),(G7,"CareSens Air"),(G7,"SIBIONICS GS3"),
 ("Dexcom ONE+","FreeStyle Libre 2 Plus"),("SIBIONICS GS1","FreeStyle Libre 2 Plus"),("SIBIONICS GS3","Ottai M8"),("Anytime 5","iCan i6"),("Simplera Sync","Guardian 4")]: versus(a,b)

pills=lambda xs: "\n".join(f'          <li><a href="../{x}/">{e(P[x]["h1"])}</a></li>' for x in xs)
opts=lambda sel: "".join(f'<option{" selected" if n==sel else ""}>{e(n)}</option>' for n in sorted(V,key=str.lower))
VJ=json.dumps({n:[v[0],v[1],every(v[2]),size(v[3]),v[4],v[5],v[3],home(n),STATUS.get(home(n),NO)] for n,v in V.items()},ensure_ascii=False).replace("<","\\u003c")
add("compare",f"Compare {len(V)} CGM sensors side by side","Compare any two CGMs",f"Pick any two of {len(V)} glucose sensors and compare their real size, wear time, warm-up and reading interval side by side.","",
"Pick two sensors. They are drawn to the same scale.",[],[],["longest-lasting-cgm","smallest-cgm","cgm-warm-up-time"])
P["compare"]["tool"]=f'''
        <div class="duel">
          <div><label for="a">First sensor</label><select id="a">{opts("LinX")}</select></div>
          <div><label for="b">Second sensor</label><select id="b">{opts(L3)}</select></div>
          <div class="arena" aria-hidden="true"><span>{puck(V["LinX"][3])}</span><span>{puck(V[L3][3])}</span></div>
        </div>
        <div id="result" aria-live="polite">
{specs(["LinX",L3])}
        </div>
        <script type="application/json" id="data">{VJ}</script>
        <h2>Popular comparisons</h2>
        <ul class="links">
{pills(COMPARED)}
        </ul>'''

GUIDES=["compare","what-is-a-cgm","cgm-without-prescription","longest-lasting-cgm","smallest-cgm","cgm-warm-up-time","aidex-vs-linx","dexcom-g7-vs-freestyle-libre-3-plus","freestyle-libre-2-vs-3","stelo-vs-lingo","dexcom-g6-discontinued"]
guide_links="\n".join(f'          <li><a href="./{g}/">{e(P[g]["h1"])}</a></li>' for g in GUIDES)
ICON={OK:'<path d="m5 12.5 4.5 4.5L19 7.5"/>',SOONS:'<circle cx="12" cy="12" r="8"/><path d="M12 7.5V12l3 2"/>',NO:'<path d="M6 12h12"/>'}
def band(root,ok,hub=False):
    sensors="#works" if hub else "../#works"
    cta=(f'<a class="primary" href="{root}get-started/#connect">Connect your sensor</a>' if ok else f'<a class="primary" href="{sensors}">See sensors that work</a>')
    return f'''      <section class="band" aria-labelledby="app">
        <div>
          <h2 id="app">See what your glucose is telling you</h2>
          <p>OpenGlucose puts your readings next to meals, sleep and movement, so you can look back at what happened before a peak.</p>
          <ul>
            <li>Free and open source</li>
            <li>No account needed</li>
            <li>Your readings stay on your device by default</li>
          </ul>
          <p class="buy">{cta} <a class="quiet" href="{root}">Take the tour</a></p>
        </div>
        <img src="{root}assets/now.png" width="1206" height="2436" loading="lazy" alt="The OpenGlucose Now screen with sample readings, a glucose curve and markers for sleep, a meal and exercise.">
      </section>'''
def render(slug,p):
    url=f"https://openglucose.app/get-a-sensor/{slug}/"
    title=p["title"]+" · OpenGlucose" if len(p["title"])<=46 else p["title"]
    assert len(title)<=62,(slug,len(title)); assert 90<=len(p["desc"])<=160,(slug,len(p["desc"]))
    ld=json.dumps({"@context":"https://schema.org","@graph":[
      {"@type":"WebPage","@id":url,"url":url,"name":p["title"],"description":p["desc"],"inLanguage":"en","dateModified":MODIFIED,"isPartOf":{"@type":"WebSite","name":"OpenGlucose","url":"https://openglucose.app/"}},
      {"@type":"BreadcrumbList","itemListElement":[{"@type":"ListItem","position":i,"name":n,"item":u} for i,(n,u) in enumerate([("OpenGlucose","https://openglucose.app/"),("CGM sensors",URL),(p["h1"],url)],1)]}]},ensure_ascii=False).replace("<","\\u003c")
    status=f'<p class="status {dict(zip((OK,SOONS,NO),("ok","wait","no")))[p["status"]]}"><svg viewBox="0 0 24 24" aria-hidden="true">{ICON[p["status"]]}</svg>{p["status"]}</p>\n          ' if p["status"] else ""
    pics="".join(f'<li>{puck(V[n][3])}<span>{e(n)}</span></li>' for n in p["show"])
    pics=f'\n        <ul class="pics" aria-label="Sensors drawn to the same scale">{pics}</ul>' if pics else ""
    body="\n".join(f'''        <h2>{e(q)}</h2>
{a if a.lstrip().startswith("<div") else "        "+a}''' for q,a in p["body"])
    rel="\n".join(f'          <li><a href="../{r}/">{e(P[r]["h1"])}</a></li>' for r in p["rel"])
    ok=p["status"]==OK
    show=band("../../",ok)
    return f'''<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="referrer" content="no-referrer">
    <meta name="description" content="{e(p["desc"])}">
    <title>{e(title)}</title>
    <link rel="canonical" href="{url}">
    <meta property="og:type" content="website">
    <meta property="og:site_name" content="OpenGlucose">
    <meta property="og:url" content="{url}">
    <meta property="og:title" content="{e(p["title"])}">
    <meta property="og:description" content="{e(p["desc"])}">
    <meta property="og:image" content="https://openglucose.app/assets/sensors-share.png">
    <meta property="og:image:alt" content="Glucose sensors of different sizes.">
    <meta name="twitter:card" content="summary_large_image">
    <script type="application/ld+json">{ld}</script>
    <link rel="icon" href="../../assets/mark.svg" type="image/svg+xml">
    <link rel="stylesheet" href="../../site.css">
    <link rel="stylesheet" href="../sensors.css?v=4">{chr(10)+'    <script src="../compare.js" defer></script>' if slug=="compare" else ""}
  </head>
  <body id="top" tabindex="-1">
    <a href="#main" class="skip">Skip to content</a>
    <header>
      <a class="brand" href="../../"><span class="mark" aria-hidden="true"></span>OpenGlucose</a>
      <nav aria-label="Main">
        <a href="../">CGM sensors</a>
        <a href="../../get-started/">Get started</a>
        <a href="../../support/">Support</a>
      </nav>
    </header>
    <main id="main" tabindex="-1">
      <article class="page">
        <nav class="crumbs" aria-label="Breadcrumb"><a href="../">All CGM sensors</a></nav>
        <div class="top">
          <h1>{e(p["h1"])}</h1>
          {status}<p class="answer">{e(p["answer"])}</p>
        </div>{pics}{p.get("tool","")}
{body}
      </article>
{show}
      <section class="guides" aria-labelledby="more">
        <h2 id="more">Read next</h2>
        <ul>
{rel}
        </ul>
      </section>
      <p class="notes">Checked {CHECKED}. Specifications come from <a href="https://www.diabetotech.com/">Diabetotech’s 2027 overview</a> and the makers, and can differ by country. Check the label and instructions that come with your sensor. Spotted a mistake? <a href="https://github.com/shroominic/OpenGlucose/issues">Tell us on GitHub</a>.</p>
      <p class="notes">OpenGlucose is an independent open-source app for wellness and reference only. Do not use it for diagnosis, dosing, treatment decisions or emergency monitoring.</p>
    </main>
    <footer>
      <a href="https://github.com/shroominic/OpenGlucose">OpenGlucose on GitHub ↗</a>
      <a href="#top">Back to top ↑</a>
    </footer>
  </body>
</html>
'''

faq="\n".join(f'''        <details>
          <summary><h3>{q}</h3></summary>
          <p>{a}</p>
        </details>''' for q,a in FAQ)
page=f'''<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="referrer" content="no-referrer">
    <meta name="description" content="{DESC}">
    <title>{TITLE}</title>
    <link rel="canonical" href="https://openglucose.app/get-a-sensor/">
    <meta property="og:type" content="website">
    <meta property="og:site_name" content="OpenGlucose">
    <meta property="og:url" content="{URL}">
    <meta property="og:title" content="Find your CGM sensor">
    <meta property="og:description" content="{DESC}">
    <meta property="og:image" content="https://openglucose.app/assets/sensors-share.png">
    <meta property="og:image:width" content="1200">
    <meta property="og:image:height" content="630">
    <meta property="og:image:alt" content="AiDEX and LinX work with OpenGlucose now. More glucose sensors are coming.">
    <meta name="twitter:card" content="summary_large_image">
    <script type="application/ld+json">{LD}</script>
    <link rel="icon" href="../assets/mark.svg" type="image/svg+xml">
    <link rel="stylesheet" href="../site.css">
    <link rel="stylesheet" href="./sensors.css?v=4">
    <script src="./sensors.js" defer></script>
  </head>
  <body id="top" tabindex="-1">
    <a href="#main" class="skip">Skip to content</a>
    <header>
      <a class="brand" href="../"><span class="mark" aria-hidden="true"></span>OpenGlucose</a>
      <nav aria-label="Main">
        <a href="../get-started/">Get started</a>
        <a href="../support/">Support</a>
        <a href="../privacy/">Privacy</a>
      </nav>
    </header>
    <main id="main" tabindex="-1">
      <div class="intro">
        <h1>Find your CGM sensor</h1>
        <p>{total} glucose monitors compared. Two work with OpenGlucose today.</p>
        <form role="search" hidden>
          <svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="10.5" cy="10.5" r="6.5"/><path d="m15.5 15.5 5 5"/></svg>
          <input type="search" aria-label="Search sensors by brand or model" placeholder="Brand or model" autocomplete="off" spellcheck="false">
        </form>
        <p class="sr-only" role="status"></p>
        <p class="try"><a href="./compare/">Compare any two sensors</a></p>
      </div>

      <section class="now" aria-labelledby="works" data-list>
        <h2 id="works"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="m5 12.5 4.5 4.5L19 7.5"/></svg>Works now</h2>
        <ul>
          <li data-find="microtech aidex glucorx wellion 微泰">
            <span class="spot" aria-hidden="true">{puck((35,21))}</span>
            <div>
              <h3><a href="./aidex/">AiDEX</a></h3>
              <p>14 days. Also sold as GlucoRx AiDEX.</p>
              <p class="buy"><a href="https://www.glucorx.co.uk/glucorx-aidex/">Buy in the UK</a></p>
            </div>
          </li>
          <li data-find="microtech linx lynx s1 g9 aidex x buzud vixxa 2 beato diaexpert medlevensohn evocheck wellion 微泰">
            <span class="spot" aria-hidden="true">{puck((22,22))}</span>
            <div>
              <h3><a href="./linx/">LinX</a></h3>
              <p>15 days. Also sold as AiDEX X.</p>
              <p class="buy"><a href="https://glucotrack.eu/products/linx-cgm-szenzor">Buy in Europe</a> <a href="https://www.linxcgm.co.za/">Buy in South Africa</a></p>
            </div>
          </li>
        </ul>
        <p class="fine">The newer LinX S1 and some regional or rebranded versions are untested. Somewhere else? <a href="https://microtechmd.com/support/contact-us">Ask the maker for a local seller</a>.</p>
      </section>

      <section class="soon" aria-labelledby="coming" data-list>
        <h2 id="coming"><svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="8"/><path d="M12 7.5V12l3 2"/></svg>Coming soon</h2>
        <p class="fine">We’re working on these. They don’t show glucose in OpenGlucose yet, so don’t buy one for it.</p>
        <ul class="wall">
{chr(10).join(map(tile,SOON))}
        </ul>
      </section>

      <section class="rest" aria-labelledby="others" data-list>
        <h2 id="others">Not supported yet</h2>
        <ul class="wall">
{chr(10).join(map(tile,R))}
        </ul>
      </section>

      <p class="empty" hidden>No sensor by that name. Try the brand on the box, or <a href="https://github.com/shroominic/OpenGlucose/issues">tell us what’s missing</a>.</p>

      <section class="guides" aria-labelledby="guides">
        <h2 id="guides">Guides</h2>
        <ul>
{guide_links}
        </ul>
      </section>

      <section class="faq" aria-labelledby="questions">
        <h2 id="questions">CGM questions</h2>
{faq}
      </section>

{band("../",True,True)}
      <p class="notes">{total} sensor families, checked December 2026. Each shows the newest version we could confirm on sale, which can differ by country. Sensors are drawn to scale with simplified shapes. A dashed outline means we have no confirmed size. Sizes and wear times come from <a href="https://www.diabetotech.com/">Diabetotech’s 2027 overview</a>, manufacturers and <a href="https://zelumi.com/catalog?category=cgm">Zelumi</a>. Missing one? <a href="https://github.com/shroominic/OpenGlucose/issues">Tell us on GitHub</a>.</p>
      <p class="notes">OpenGlucose is for wellness and reference only. Do not use it for diagnosis, dosing, treatment decisions or emergency monitoring.</p>
    </main>
    <footer>
      <a href="https://github.com/shroominic/OpenGlucose">OpenGlucose on GitHub ↗</a>
      <a href="#top">Back to top ↑</a>
    </footer>
  </body>
</html>
'''


assert set(PAGE.values())<=set(P)
out=ROOT/"get-a-sensor"
(out/"index.html").write_text(page)
for slug_,p in P.items():
    (out/slug_).mkdir(exist_ok=True); (out/slug_/"index.html").write_text(render(slug_,p))
urls=["","get-a-sensor/"]+[f"get-a-sensor/{x}/" for x in P]+["get-started/","get-started/download/","android/","support/","privacy/"]
(ROOT/"sitemap.xml").write_text('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'+"".join(f"  <url><loc>https://openglucose.app/{u}</loc>"+(f"<lastmod>{MODIFIED}</lastmod>" if u.startswith("get-a-sensor/") else "")+"</url>\n" for u in urls)+"</urlset>\n")
print(f"{total} sensor families, {len(P)} subpages")

