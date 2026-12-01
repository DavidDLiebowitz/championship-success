// Extract round-progression rules from the World Athletics Championships Statistics Handbook
// (Doha 2019 edition; reprints every round of every World Championships 1983-2017), e.g.
//   "First round (First 3 & 5 fastest to second round) (Aug 14) Heat 1: (-0.6) 1, Mitchell 10.26; ..."
// Usage: node 11_parse_handbook_rules.js <pdf> <tag>  -> data/clean/rules_handbook_<tag>.csv
// Method: each page is cropped into its left and right column (pdftotext -marginr/-marginl), columns are
// read in order, and every round header is captured with the heat results that follow it. Headings for the
// championship year are not in reliable reading order, so rounds are later matched to the WA results by the
// heat winners' times (see 12_build_round_rules.R), not by parsed headings.
const fs=require("fs"),{execFileSync}=require("child_process");
const [pdf,tag]=process.argv.slice(2);
const info=execFileSync("pdfinfo",[pdf]).toString(); const W=+info.match(/Page size:\s+([\d.]+)/)[1];
const NP=+info.match(/Pages:\s+(\d+)/)[1]; const half=String(Math.round(W/2));
const run=a=>execFileSync("pdftotext",[...a,"-enc","UTF-8",pdf,"-"],{maxBuffer:1e9}).toString("utf8").split("\f");
const L=run(["-marginr",half]), R=run(["-marginl",half]), H=run(["-layout"]);
const ROUND=/(Preliminary round|First round|Second round|Quarter-finals?|Semi-finals?|Heats|Round [123])\s*\(([^)]*(?:to|fastest|qualif)[^)]*)\)/gi;
const STOP=/(Preliminary round|First round|Second round|Quarter-finals?|Semi-finals?|Heats|Round [123])\s*\([^)]*\)|Final \(/;
const out=[], dqs=[];
for(let p=0;p<NP;p++){
  const head=(H[p]||"").split("\n").slice(0,2).join(" ");
  // running heads are sometimes letter-spaced ("P A S T R E S U L T S") or missing (e.g., doping-violation pages
  // inside the 100m section); spaces are removed before matching, and pages without a usable head keep sex "?"
  // (rounds are matched to WA cells by heat winners' times, so the head is only a tie-breaker)
  const hn=head.replace(/\s+/g,"");
  const m=hn.match(/PASTRESULTS\/WORLDCHAMPS(MEN|WOMEN)\S?S(.*?)\d*$/i);
  const sex=m?(/^WOMEN/i.test(m[1])?"F":"M"):"?", ev_hdr=m?m[2]:"";
  // no page is skipped on its running head (e.g., "MARATHON, 3000mSC" pages carry steeplechase rounds); relay and
  // field-event rounds are dropped later because they do not match any individual running cell
  // text of this page (left then right column) plus the next page, so results that run over a page are kept
  const txt=[L[p],R[p],L[p+1]||"",R[p+1]||""].join("\n");
  const own=(L[p]+"\n"+R[p]).length; let x; ROUND.lastIndex=0;
  while((x=ROUND.exec(txt))){
    if(x.index>=own) break;
    let rest=txt.slice(x.index+x[0].length); const s=rest.search(STOP); if(s>0) rest=rest.slice(0,s);
    rest=rest.replace(/\s+/g," ");
    const heats=[...rest.matchAll(/Heat (\d+):?\s*(?:\(([-+]?\d+\.\d)\))?\s*1,\s*([^;]+?)\s+(\d{1,2}:\d{2}\.\d{2}|\d{1,2}\.\d{2})/g)]
      .map(h=>({h:+h[1],w:h[3].trim(),t:h[4]}));
    // races without "Heat n:" labels (a single race) are rare in rounds before the final
    // disqualified athletes keep their original mark in parentheses: "Ben Johnson CAN DQ (10.24)" or, with the
    // rule cited, "Samuel Francis QAT DQ (r10.8) (10.20)"; the heat is the nearest preceding "Heat n:" label
    for(const hs of rest.split(/(?=Heat \d+:)/)){
      const hn=(hs.match(/^Heat (\d+):/)||[])[1];
      // rule codes: r10.x / r32 / r40 = anti-doping (retroactive annulment); r1xx = in-race technical infraction
      for(const d of hs.matchAll(/(?:^|[;:)]\s*)(?:\(?(\d+),?\)?\s*)?([^;:()]*?[A-Za-zÀ-ÿ][^;:()]*?)\s+DQ\s*(?:\((r[^)]*)\)\s*)?\((\d{1,2}:\d{2}\.\d{2}|\d{1,2}\.\d{2})\)/g))
        dqs.push({page:p+1,hb_rule:x[2].replace(/\s+/g," "),heat:hn||"",orig_place:d[1]||"",name:d[2].trim(),rule_code:d[3]||"",mark:d[4]});
    }
    out.push({page:p+1,sex,ev_hdr,hb_round:x[1],hb_rule:x[2].replace(/\s+/g," "),
      n_heats:heats.length?Math.max(...heats.map(h=>h.h)):"",
      winners:heats.map(h=>h.h+":"+h.t).join("|"), winner_names:heats.map(h=>h.w).join("|")});
  }
}
const esc=s=>/[",\n]/.test(String(s))?`"${String(s).replace(/"/g,'""')}"`:s;
const keys=["page","sex","ev_hdr","hb_round","hb_rule","n_heats","winners","winner_names"];
fs.writeFileSync(`../data/clean/rules_handbook_${tag}.csv`,[keys.join(","),...out.map(o=>keys.map(k=>esc(o[k])).join(","))].join("\n")+"\n");
console.log(out.length,"round headers;",out.filter(o=>o.winners).length,"with heat winners");
const dk=["page","hb_rule","heat","orig_place","name","rule_code","mark"];
fs.writeFileSync(`../data/clean/handbook_dq_marks_${tag}.csv`,[dk.join(","),...dqs.map(o=>dk.map(k=>esc(o[k])).join(","))].join("\n")+"\n");
console.log(dqs.length,"disqualified athletes with original marks");
