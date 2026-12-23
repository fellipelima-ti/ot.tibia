// FolgaOt - varredura do mapa .otbm atras de bugs (teleportes, escadas e buracos para o vazio, itens sem chao, uids repetidos)
// Compilar: g++ -O2 -std=c++17 -o /tmp/varrer_mapa tools/varrer_mapa.cpp
// Usar (na pasta do servidor): /tmp/varrer_mapa tipos.txt data/world/otservbr.otbm andavel.bin [mapas extras .otbm...] > problemas.tsv
// tipos.txt: "id tipo" por linha (down/north/south/east/west/southalt/eastalt/ladder/ropespot), tirado do items.xml
#include <cstdio>
#include <cstdint>
#include <cstring>
#include <vector>
#include <string>
#include <unordered_map>
#include <map>
#include <fstream>
#include <sstream>
#include <array>
#include <iterator>
using namespace std;
static const uint8_t ESC=0xFD, START=0xFE, END=0xFF;
struct Tipo { int grupo=0; uint32_t flags=0; };
unordered_map<int,Tipo> tipos;          // items.otb (server id = client id aqui)
unordered_map<int,string> passagem;     // tipos.txt
// bitmaps: chave = (x>>8, y>>8, z) -> 2 bits por posicao (tem chao, andavel)
unordered_map<uint64_t, vector<uint8_t>> chao, anda;
static inline uint64_t chave(int x,int y,int z){ return ((uint64_t)(x>>8)<<24)|((uint64_t)(y>>8)<<8)|(uint64_t)z; }
static inline void marca(unordered_map<uint64_t, vector<uint8_t>>& m,int x,int y,int z){ auto& v=m[chave(x,y,z)]; if(v.empty()) v.assign(8192,0); int i=((y&255)<<8)|(x&255); v[i>>3]|=1<<(i&7);}
static inline bool tem(unordered_map<uint64_t, vector<uint8_t>>& m,int x,int y,int z){ auto it=m.find(chave(x,y,z)); if(it==m.end()) return false; int i=((y&255)<<8)|(x&255); return it->second[i>>3]&(1<<(i&7)); }
struct Prob { int x,y,z; string tipo; int item; int dx,dy,dz; };
vector<Prob> checar;   // destinos a conferir depois
vector<Prob> probs;
unordered_map<int, vector<array<int,3>>> uids;
vector<uint8_t> d; size_t p;
static vector<uint8_t> props(){ vector<uint8_t> o; while(true){ uint8_t b=d[p]; if(b==ESC){o.push_back(d[p+1]); p+=2;} else if(b==START||b==END) return o; else {o.push_back(b); p++;} } }
static void pular(){ int prof=0; while(true){ uint8_t b=d[p]; if(b==ESC){p+=2; continue;} if(b==START) prof++; else if(b==END){ prof--; if(prof==0){p++; return;} } p++; } }
static uint16_t u16(const vector<uint8_t>& v,size_t i){ return v[i]|(v[i+1]<<8); }
struct ItemLido { int id; int aid=0, uid=0; int tx=-1,ty,tz; };
static void attrs(const vector<uint8_t>& pr, size_t i, ItemLido& it){
	while(i<pr.size()){ uint8_t a=pr[i++];
		switch(a){
		case 4: it.aid=u16(pr,i); i+=2; break; case 5: it.uid=u16(pr,i); i+=2; break;
		case 8: it.tx=u16(pr,i); it.ty=u16(pr,i+2); it.tz=pr[i+4]; i+=5; break;
		case 1: case 6: case 7: case 19: { int n=u16(pr,i); i+=2+n; break; }
		case 10: case 22: i+=2; break; case 12: case 14: case 15: case 17: i+=1; break;
		case 16: case 18: case 20: case 21: i+=4; break;
		default: return; }
	}
}
static void lerItem(vector<ItemLido>& lista){ p+=2; auto pr=props(); ItemLido it; it.id=u16(pr,0); attrs(pr,2,it); lista.push_back(it); while(d[p]==START) pular(); p++; }
int main(int argc,char**argv){
	// items.otb
	{ ifstream f("data/items/items.otb",ios::binary); d.assign(istreambuf_iterator<char>(f),{}); p=6; props();
	  while(d[p]==START){ int grupo=d[p+1]; p+=2; auto pr=props(); while(d[p]==START) pular(); p++;
		uint32_t fl=pr[0]|(pr[1]<<8)|(pr[2]<<16)|((uint32_t)pr[3]<<24); size_t i=4;
		while(i+3<=pr.size()){ int a=pr[i]; int ln=u16(pr,i+1); if(a==0x10){ tipos[u16(pr,i+3)]={grupo,fl}; } i+=3+ln; } } }
	{ ifstream f(argv[1]); string l; while(getline(f,l)){ istringstream s(l); int id; string k; s>>id>>k; passagem[id]=k; } }
	long ntiles=0;
	vector<array<int,4>> templos;
	vector<string> mapas; mapas.push_back(argv[2]); for(int a=4;a<argc;a++) mapas.push_back(argv[a]);
	for(size_t mi=0; mi<mapas.size(); mi++){
	bool principal = mi==0;
	size_t nprobs=probs.size(), nchecar=checar.size();
	{ ifstream f(mapas[mi],ios::binary); d.assign(istreambuf_iterator<char>(f),{}); }
	p=4; p+=2; props(); p+=2; props();
	while(d[p]==START){
		int tipo=d[p+1];
		if(tipo==12){ p+=2; props(); while(d[p]==START){ size_t ini=p; p+=2; auto pr=props(); if(pr.size()>=4){ int n=u16(pr,4); size_t q=6+n; if(q+5<=pr.size()) templos.push_back({u16(pr,q),u16(pr,q+2),pr[q+4],(int)u16(pr,0)}); } while(d[p]==START) pular(); p++; } p++; continue; }
		if(tipo!=4){ pular(); continue; }
		p+=2; auto pr=props(); int bx=u16(pr,0), by=u16(pr,2), bz=pr[4];
		while(d[p]==START){
			int tt=d[p+1]; p+=2; auto tp=props(); int x=bx+tp[0], y=by+tp[1], z=bz; ntiles++;
			vector<ItemLido> its; size_t i=2+(tt==14?4:0);
			while(i<tp.size()){ uint8_t a=tp[i++]; if(a==3) i+=4; else if(a==9){ ItemLido it; it.id=u16(tp,i); i+=2; its.push_back(it);} else break; }
			while(d[p]==START){ if(d[p+1]==6) lerItem(its); else pular(); }
			p++;
			bool temChao=false, bloq=false;
			for(size_t k=0;k<its.size();k++){ auto t=tipos.find(its[k].id);
				if(t==tipos.end()){ probs.push_back({x,y,z,"item_desconhecido",its[k].id,0,0,0}); continue; }
				if(k==0 && t->second.grupo==1) temChao=true;
				if(t->second.flags&1) bloq=true; }
			if(temChao){ marca(chao,x,y,z); if(!bloq) marca(anda,x,y,z); }
			else if(!its.empty()) probs.push_back({x,y,z,"sem_chao",its[0].id,0,0,0});
			for(auto& it: its){
				if(it.uid>=1000) uids[it.uid].push_back({x,y,z});
				if(it.tx>=0){ if(it.tx==0&&it.ty==0) probs.push_back({x,y,z,"teleporte_sem_destino",it.id,0,0,0}); else checar.push_back({x,y,z,"teleporte",it.id,it.tx,it.ty,it.tz}); }
				auto ps=passagem.find(it.id); if(ps==passagem.end()) continue; const string& k=ps->second;
				if(it.aid>0 && k=="ladder") {} // escadas com script tambem levam para cima
				if(k=="down") checar.push_back({x,y,z,"desce",it.id,x,y,z+1});
				else if(k=="north") checar.push_back({x,y,z,"sobe",it.id,x,y-1,z-1});
				else if(k=="south") checar.push_back({x,y,z,"sobe",it.id,x,y+1,z-1});
				else if(k=="east") checar.push_back({x,y,z,"sobe",it.id,x+1,y,z-1});
				else if(k=="west") checar.push_back({x,y,z,"sobe",it.id,x-1,y,z-1});
				else if(k=="southalt") checar.push_back({x,y,z,"sobe",it.id,x,y+2,z-1});
				else if(k=="eastalt") checar.push_back({x,y,z,"sobe",it.id,x+2,y,z-1});
				else if(k=="ladder") checar.push_back({x,y,z,"escada_mao",it.id,x,y+1,z-1});
				else if(k=="ropespot" && &it==&its[0]) checar.push_back({x,y,z,"corda",it.id,x,y+1,z-1});
			}
		}
		p++;
	}
	if(!principal){ probs.resize(nprobs); checar.resize(nchecar); }
	}
	fprintf(stderr,"tiles: %ld\n",ntiles);
	auto perto=[&](int x,int y,int z,bool exigeAndavel){ for(int dx=-1;dx<=1;dx++) for(int dy=-1;dy<=1;dy++){ if(exigeAndavel? tem(anda,x+dx,y+dy,z): tem(chao,x+dx,y+dy,z)) return true; } return false; };
	for(auto& c: checar){
		if(c.tipo=="teleporte"){ if(!tem(chao,c.dx,c.dy,c.dz)) probs.push_back({c.x,c.y,c.z,"teleporte_para_vazio",c.item,c.dx,c.dy,c.dz}); else if(!tem(anda,c.dx,c.dy,c.dz) && !perto(c.dx,c.dy,c.dz,true)) probs.push_back({c.x,c.y,c.z,"teleporte_para_bloqueado",c.item,c.dx,c.dy,c.dz}); }
		else if(c.dz<0||c.dz>15) {}
		else if(!perto(c.dx,c.dy,c.dz,false)) probs.push_back({c.x,c.y,c.z,c.tipo+"_para_vazio",c.item,c.dx,c.dy,c.dz});
	}
	for(auto& t: templos) if(!tem(anda,t[0],t[1],t[2])) probs.push_back({t[0],t[1],t[2],"templo_bloqueado",t[3],0,0,0});
	for(auto& u: uids) if(u.second.size()>1) for(auto& q: u.second) probs.push_back({q[0],q[1],q[2],"uid_repetido",u.first,0,0,0});
	for(auto& b: probs) printf("%s\t%d\t%d\t%d\t%d\t%d\t%d\t%d\n", b.tipo.c_str(), b.x,b.y,b.z,b.item,b.dx,b.dy,b.dz);
	// grava o mapa de "andavel" para os testes de spawn e casa
	FILE* f=fopen(argv[3],"wb"); for(auto& kv: anda){ fwrite(&kv.first,8,1,f); fwrite(kv.second.data(),1,8192,f);} fclose(f);
	return 0;
}
