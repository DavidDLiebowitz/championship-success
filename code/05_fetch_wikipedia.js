// Fetch rendered Wikipedia pages for each championship event (qualification markers Q/q/qR/qJ; 1984-92 Olympics)
const fs=require("fs"); const OUT="../data/raw/wikipedia"; fs.mkdirSync(OUT,{recursive:true});
const UA="ChampionshipSuccessResearch/1.0 (academic research; contact via university)";
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const WC=[1983,1987,1991,1993,1995,1997,1999,2001,2003,2005,2007,2009,2011,2013,2015,2017,2019,2022,2023,2025];
const OG=[[1984,1984],[1988,1988],[1992,1992],[1996,1996],[2000,2000],[2004,2004],[2008,2008],[2012,2012],[2016,2016],[2021,2020]];
const EV=[["M","100m","100 metres"],["M","200","200 metres"],["M","400","400 metres"],["M","800","800 metres"],["M","1500","1500 metres"],["M","5000","5000 metres"],["M","10000","10,000 metres"],["M","110H","110 metres hurdles"],["M","400H","400 metres hurdles"],["M","3000SC","3000 metres steeplechase"],
 ["F","100m","100 metres"],["F","200","200 metres"],["F","400","400 metres"],["F","800","800 metres"],["F","1500","1500 metres"],["F","3000","3000 metres"],["F","5000","5000 metres"],["F","10000","10,000 metres"],["F","100H","100 metres hurdles"],["F","400H","400 metres hurdles"],["F","3000SC","3000 metres steeplechase"]];
function titles(type,y,yy,sex,name){const g=sex=="M"?"Men's":"Women's";
 if(type=="OG") return [`Athletics at the ${yy} Summer Olympics – ${g} ${name}`];
 return [`${y} World Athletics Championships – ${g} ${name}`,`${y} World Championships in Athletics – ${g} ${name}`];}
(async()=>{
 const jobs=[]; for(const y of WC) jobs.push(["WC",y,y]); for(const [y,yy] of OG) jobs.push(["OG",y,yy]);
 const index=[];
 for(const [type,y,yy] of jobs) for(const [sex,disc,name] of EV){
   if(disc=="3000"&&y>1995) continue; if(disc=="3000SC"&&sex=="F"&&y<2005) continue; if(disc=="5000"&&sex=="F"&&y<1995) continue;
   const f=`${OUT}/${y}_${type}_${sex}_${disc}.json`;
   if(fs.existsSync(f)){index.push({y,type,sex,disc,file:f});continue;}
   let got=null;
   for(const t of titles(type,y,yy,sex,name)){
     const u=`https://en.wikipedia.org/w/api.php?action=parse&page=${encodeURIComponent(t)}&prop=text&redirects=1&format=json&formatversion=2`;
     let j=null; for(let a=0;a<5&&!j;a++){ const r=await fetch(u,{headers:{"user-agent":UA,"api-user-agent":UA}}); const tx=await r.text(); await sleep(2000); try{j=JSON.parse(tx)}catch(e){await sleep(20000*(a+1));} }
     if(!j) continue;
     if(j.parse){got={title:j.parse.title,html:j.parse.text};break;}
   }
   if(got){fs.writeFileSync(f,JSON.stringify(got));index.push({y,type,sex,disc,file:f,title:got.title});}
   else console.log("missing",y,type,sex,disc);
 }
 console.log("fetched",index.length);
})();
