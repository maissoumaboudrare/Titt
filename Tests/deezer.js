'use strict'
const fs = require('node:fs')
const vm = require('node:vm')
const assert = require('node:assert/strict')
const body = fs.readFileSync('Sources/Deezer.swift','utf8').match(/#"""([\s\S]*?)"""#/)[1]
let checks = 0
function eq(actual,expected){ assert.deepEqual(actual,expected); ++checks }
const audio={volume:0.6,currentTime:17,duration:203,paused:true,readyState:2,currentSrc:'blob:track',
 seekable:{length:1,start:()=>3,end:()=>202},play(){this.paused=false},pause(){this.paused=true}}
let clicked='', address=''
const buttons=['next','prev','lyrics','queue','add_favorite']
const doc={title:'Test - Deezer',querySelector(q){
  if(q.includes('lyrics_active_line')) return {textContent:'Ligne test'}
  if(q.includes('queue_next_track')) return {textContent:'Ensuite'}
  const name=buttons.find(b=>q.includes('player_control_'+b+'"'))
  if(name)return {tagName:'BUTTON',getAttribute(){return null},click(){clicked=name}}
  return null
},querySelectorAll(q){
  if(q==='audio')return [audio]
  return ['/fr/playlist/123','/playlist/123?query=1','https://invalid.com/playlist/9','/playlist/1bad','/fr/playlist/607'].map(p=>({href:new URL(p,'https://www.deezer.com').href,textContent:'Mix'}))
}}
const context={URL,location:{hostname:'www.deezer.com',origin:'https://www.deezer.com',protocol:'https:',assign(s){address=s}},
 navigator:{mediaSession:{metadata:{title:'Essai',album:'Album',artist:'Exemple',artwork:[{src:'https://e-cdn-images.dzcdn.net/a.jpg'}]}}},document:doc}
const act=vm.runInNewContext('('+body+')',context)
const read=()=>JSON.parse(act('read'))
const first = read()
for(const [key,value] of Object.entries({title:'Essai',artist:'Exemple',album:'Album',elapsed:17,duration:203,playing:false,volume:0.6,seekable:true,favorite:false,lyric:'Ligne test',upcoming:'Ensuite',artwork:'https://e-cdn-images.dzcdn.net/a.jpg'})) eq(first[key],value)
eq(act('toggle'),'ok');eq(audio.paused,false);act('toggle');eq(audio.paused,true)
for(const [key,b] of Object.entries({next:'next',previous:'prev',lyrics:'lyrics',queue:'queue',favorite:'add_favorite'})){
  eq(act(key,first.key),'ok');eq(clicked,b)
}
eq(act('seek:29',first.key),'ok');eq(audio.currentTime,29)
eq(act('seek:0',first.key),'unavailable');eq(act('seek:208',first.key),'unavailable')
eq(act('volume:0.3'),'ok');eq(audio.volume,0.3)
eq(act('volume:1.2'),'unavailable');eq(act('volume:NaN'),'unavailable')
eq(JSON.parse(act('playlists')).map(p=>p.id),['123','607'])
eq(act('playlist:123'),'ok');eq(address,'/playlist/123')
eq(act('playlist:1?evil'),'unavailable')
context.navigator.mediaSession.metadata.title = 'New'
eq(act('favorite',first.key),'changed');eq(act('seek:13',first.key),'changed')
audio.duration = Infinity
eq(read().duration,null);eq(read().seekable,false)
context.navigator.mediaSession=null
eq(read().tabTitle,'Test - Deezer');eq(read().title,'')
context.location.protocol='http:'
eq(act('read'),null)
context.location.protocol='https:'
context.location.hostname='www.deezer.com.invalid'
for(const action of ['read','toggle','playlists','playlist:1'])eq(act(action),null)
console.log(checks+' Deezer fixture checks passed')
