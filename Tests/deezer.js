// Run the same JavaScript as the integrated player on isolated DOM fixtures.
const fs = require('node:fs')
const vm = require('node:vm')
const assert = require('node:assert/strict')
const src = fs.readFileSync('Sources/Deezer.swift','utf8')
const scripts = [...src.matchAll(/#"""([\s\S]*?)"""#/g)].map(m=>m[1])
assert.equal(scripts.length,2)
const audio={volume:0.6,currentTime:17,duration:203,paused:true,play(){this.paused=false}}
let clicked=false
const context={location:{hostname:'www.deezer.com'},navigator:{mediaSession:{metadata:{title:'Essai',artist:'Exemple',artwork:[{src:'https://e-cdn-images.dzcdn.net/a.jpg'}]}}}, document:{title:'Test - Deezer',querySelector(q){
 if(q==='audio,video') return audio
 if(q.includes('lyrics_active_line'))return {textContent:'Ligne test'}
 if(q.includes('player_control_next'))return {click(){clicked=true}}
 return null
}}}
const read=()=>vm.runInNewContext(scripts[0],context)
const act=cmd=>vm.runInNewContext(scripts[1].replace('\\#(action)',cmd),context)
assert.equal(read().title,'Essai')
assert.equal(read().artist,'Exemple')
assert.equal(read().elapsed,17)
assert.equal(read().lyric,'Ligne test')
act('toggle');assert.equal(audio.paused,false)
act('next');assert.equal(clicked,true)
act('seek:29');assert.equal(audio.currentTime,29)
act('volume:0.3');assert.equal(audio.volume,0.3)
context.navigator.mediaSession=null
assert.equal(read().title,'Test - Deezer')
context.location.hostname='www.deezer.com.invalid'
assert.equal(read(),null)
assert.equal(act('toggle'),false)
console.log('11 Deezer fixture checks passed')
