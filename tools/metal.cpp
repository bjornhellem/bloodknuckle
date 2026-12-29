// Plays and mixes the heavy tracks. tools/bake.sh music compiles this and bakes the result into assets/snd.
// Everything is synthesised: plucked strings through a distorted amplifier, bass, drums and synths. All riffs are our own.
//
// A bar of guitar is 16 steps: "0" palm-muted chug, "P3" power chord, "s7" single ringing note, "h12" squealing harmonic,
// "." keep ringing, "-" silence. Numbers are semitones above the lowest string. Drums: x hit, o soft hit; kick "=" follows the guitar.
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <functional>
#include <random>
#include <sstream>
#include <string>
#include <thread>
#include <vector>
using namespace std;
typedef vector<float> Buf;
const double SR = 44100, PI2 = 2 * M_PI;
const int OS = 4;   // the amplifier runs this much faster, so distortion does not fold back

struct Biquad {
	double b0 = 1, b1 = 0, b2 = 0, a1 = 0, a2 = 0, x = 0, y = 0;
	double operator()(double in) { double o = b0 * in + x; x = b1 * in - a1 * o + y; y = b2 * in - a2 * o; return o; }
	static Biquad make(char kind, double hz, double q, double db, double sr) {
		double w = PI2 * hz / sr, c = cos(w), al = sin(w) / (2 * q), A = pow(10, db / 40), a0;
		Biquad f;
		if (kind == 'l') { a0 = 1 + al; f.b0 = f.b2 = (1 - c) / 2; f.b1 = 1 - c; f.a1 = -2 * c; f.a2 = 1 - al; }
		else if (kind == 'h') { a0 = 1 + al; f.b0 = f.b2 = (1 + c) / 2; f.b1 = -(1 + c); f.a1 = -2 * c; f.a2 = 1 - al; }
		else if (kind == 'b') { a0 = 1 + al; f.b0 = al; f.b1 = 0; f.b2 = -al; f.a1 = -2 * c; f.a2 = 1 - al; }
		else { a0 = 1 + al / A; f.b0 = 1 + al * A; f.b1 = -2 * c; f.b2 = 1 - al * A; f.a1 = -2 * c; f.a2 = 1 - al / A; }
		f.b0 /= a0; f.b1 /= a0; f.b2 /= a0; f.a1 /= a0; f.a2 /= a0;
		return f;
	}
};

struct Note { double at, len; char kind; int semi; };   // seconds; kind: 0 chug, P chord, s single, h harmonic
struct Section { int times; vector<string> riff; string kick, snare, hat, crash; string lead; string synth; bool guitar = true; };
struct Song { string name; double bpm, root; vector<Section> parts; };

struct Str {   // one plucked string
	Buf d; size_t w = 0; double lp = 0, len = 0, g = 0, c = 0;
	void pluck(double hz, double t60, double tone, mt19937 &r, double sr) {
		len = sr / hz - 0.5; g = pow(0.001, 1 / (hz * t60)); c = 1 - exp(-PI2 * tone / sr);
		if (d.size() < 16384) d.assign(16384, 0);
		uniform_real_distribution<double> u(-1, 1);
		int n = int(len) + 2, pick = max(1, int(len * 0.13)); double z = 0;
		Buf e(n);
		for (int i = 0; i < n; i++) { z += (u(r) - z) * 0.35; e[i] = z; }
		for (int i = 0; i < n; i++) d[(w - n + i) & 16383] = (e[i] - e[(i + n - pick) % n]) * 1.1;
		lp = 0;
	}
	double step(double bend = 1) {
		if (len == 0) return 0;
		double p = len / bend; int k = int(p); double f = p - k;
		double v = d[(w - k) & 16383] * (1 - f) + d[(w - k - 1) & 16383] * f;
		lp += (v - lp) * c;
		d[w & 16383] = lp * g; w++;
		return v;
	}
};

// One guitar take: strings, then preamp, power stage and speaker cabinet.
Buf guitar(const vector<Note> &notes, double root, size_t n, int seed, bool lead) {
	mt19937 r(seed); uniform_real_distribution<double> u(-1, 1);
	double sr = SR * OS; Buf out(n); Str s[3];
	Biquad tight = Biquad::make('h', lead ? 200 : 105, 0.7, 0, sr), boost = Biquad::make('p', 850, 0.6, 9, sr), dc = Biquad::make('h', 60, 0.7, 0, sr), mid = Biquad::make('l', 7500, 0.7, 0, sr);
	Biquad cab[] = {Biquad::make('h', 82, 0.8, 0, sr), Biquad::make('p', 125, 1.1, 4, sr), Biquad::make('p', 430, 0.9, -5, sr), Biquad::make('p', 2500 + seed % 3 * 180, 1.0, 5.5, sr),
		Biquad::make('l', 5200, 0.75, 0, sr), Biquad::make('l', 6200, 0.7, 0, sr), Biquad::make('l', 11000, 0.7, 0, sr)};
	size_t k = 0; double gate = 0, open = 0, off = 0, t0 = 0, level = 1; char kind = '-';
	vector<double> late(notes.size()); for (auto &l : late) l = fabs(u(r)) * 0.004;   // nobody plays exactly together
	for (size_t i = 0; i < n * OS; i++) {
		double t = i / sr;
		if (k < notes.size() && t >= notes[k].at + late[k]) {
			const Note &m = notes[k]; double hz = root * pow(2, (m.semi + u(r) * 0.035) / 12); kind = m.kind; t0 = t;
			for (auto &q : s) q.len = 0;
			if (kind == '0') { s[0].pluck(hz, 0.30, 1500 + 300 * u(r), r, sr); s[1].pluck(hz * 1.4983, 0.2, 1200, r, sr); off = t + min(m.len * 0.82, 0.24); level = 1; }
			else if (kind == 'P') { s[0].pluck(hz, 7, 5200, r, sr); s[1].pluck(hz * 1.4983, 7, 5200, r, sr); s[2].pluck(hz * 2.003, 6, 5200, r, sr); off = t + m.len * 0.97; level = 0.8; }
			else if (kind == 'h') { s[0].pluck(hz * 4, 5, 9000, r, sr); s[1].pluck(hz * 6, 4, 9000, r, sr); off = t + m.len * 0.97; level = 0.9; }
			else { s[0].pluck(hz, 6, 6500, r, sr); off = t + m.len * 0.97; level = 1; }
			open = 1; k++;
		}
		if (t > off) open = 0;
		gate += (open - gate) * (open > gate ? 0.004 : 0.0011);
		double age = t - t0, bend = 1;
		if (kind == 'h') bend = 1 + 0.012 * sin(PI2 * 6 * age) * min(1.0, age * 3) - 0.05 * exp(-age * 18);
		if (kind == 's') bend = 1 + 0.004 * sin(PI2 * 5.5 * age) * min(1.0, max(0.0, age - 0.15) * 5);
		double x = (s[0].step(bend) + 0.8 * s[1].step(bend) + 0.6 * s[2].step(bend)) * level;
		x = boost(tight(x)) * (lead ? 26 : 34);
		x = tanh(x + 0.18) - 0.178;
		x = mid(dc(x)) * 4.5;
		x = tanh(x) * gate;
		for (auto &f : cab) x = f(x);
		if (i % OS == 0) out[i / OS] = x * 0.55;
	}
	return out;
}

Buf shot(double secs, function<double(double)> f) { Buf b(size_t(secs * SR)); for (size_t i = 0; i < b.size(); i++) b[i] = f(i / SR) * min(1.0, (b.size() - i) / 400.0); return b; }

struct Kit { Buf kick, snare, hat, open, crash, tom, boom; };
Kit kit() {
	static mt19937 r(3); auto noise = [] { return uniform_real_distribution<double>(-1, 1)(r); };
	auto metal = [](double t, double base) { double v = 0; for (double m : {1.0, 1.342, 1.531, 1.783, 2.083, 2.417, 2.871, 3.317}) v += sin(PI2 * base * m * t) > 0 ? 1 : -1; return v / 8; };
	Kit k;
	{ Biquad h = Biquad::make('h', 2500, 0.7, 0, SR);
	k.kick = shot(0.42, [&](double t) { double ph = 47 * t + 135.0 / 42 * (1 - exp(-t * 42)) + 700.0 / 260 * (1 - exp(-t * 260)); return tanh(1.9 * (sin(PI2 * ph) * exp(-t * 8.5) + h(noise()) * exp(-t * 210) * 1.2)) * 0.95; }); }
	{ Biquad h = Biquad::make('h', 1300, 0.7, 0, SR), l = Biquad::make('l', 9500, 0.7, 0, SR), p = Biquad::make('p', 4200, 0.8, 4, SR);
	k.snare = shot(0.45, [&](double t) { double ph = 188 * t + 1.4 * (1 - exp(-t * 60)); return tanh(2.2 * (sin(PI2 * ph) * exp(-t * 17) * 0.8 + sin(PI2 * ph * 1.73) * exp(-t * 26) * 0.4 + p(l(h(noise()))) * (exp(-t * 15) * 0.6 + exp(-t * 90) * 0.7))) * 0.85; }); }
	{ Biquad h = Biquad::make('h', 7200, 0.8, 0, SR); k.hat = shot(0.12, [&](double t) { return h(metal(t, 3170) + noise() * 0.5) * exp(-t * 48) * 0.9; }); }
	{ Biquad h = Biquad::make('h', 5200, 0.8, 0, SR); k.open = shot(0.5, [&](double t) { return h(metal(t, 2790) + noise() * 0.7) * exp(-t * 8) * 0.8; }); }
	{ Biquad h = Biquad::make('h', 2600, 0.6, 0, SR), l = Biquad::make('l', 12000, 0.7, 0, SR); k.crash = shot(2.4, [&](double t) { return l(h(metal(t, 1730) * 0.6 + noise())) * (exp(-t * 2.2) * 0.6 + exp(-t * 25) * 0.4); }); }
	{ k.tom = shot(0.5, [&](double t) { return tanh(2 * (sin(PI2 * (92 * t + 1.8 * (1 - exp(-t * 28)))) * exp(-t * 7) + noise() * exp(-t * 80) * 0.3)) * 0.8; }); }
	{ k.boom = shot(2.2, [&](double t) { return tanh(1.6 * sin(PI2 * (31 * t + 14 * (1 - exp(-t * 3)))) * exp(-t * 1.7)) * 0.9; }); }
	return k;
}

// Reverb that is already ringing when the loop starts again: the buffer goes round twice.
void room(const Buf &in, Buf &L, Buf &R, double size, double wet) {
	size_t n = in.size(); const int len[] = {1557, 1617, 1491, 1422, 1277, 1356};
	for (int side = 0; side < 2; side++) {
		Buf &o = side ? R : L; vector<Buf> c; vector<size_t> p(6, 0); vector<double> z(6, 0);
		for (int l : len) c.emplace_back(int((l + side * 23) * size), 0.f);
		Buf a1(556 + side * 23, 0.f), a2(441 + side * 23, 0.f); size_t q1 = 0, q2 = 0;
		for (size_t i = 0; i < 2 * n; i++) {
			double x = in[i % n], s = 0;
			for (int j = 0; j < 6; j++) { float &d = c[j][p[j]]; s += d; z[j] += (d - z[j]) * 0.55; d = x + z[j] * 0.8; p[j] = (p[j] + 1) % c[j].size(); }
			for (auto ap : {make_pair(&a1, &q1), make_pair(&a2, &q2)}) { float &d = (*ap.first)[*ap.second]; double y = d - 0.5 * s; d = s + 0.5 * y; s = y; *ap.second = (*ap.second + 1) % ap.first->size(); }
			if (i >= n) o[i - n] += s * wet / 6;
		}
	}
}

vector<string> split(const string &s) { stringstream f(s); vector<string> v; string t; while (f >> t) v.push_back(t); return v; }

void render(const Song &g) {
	double step = 60 / g.bpm / 4; int bars = 0; for (auto &p : g.parts) bars += p.times * p.riff.size();
	size_t n = llround(bars * 16 * step * SR); const Kit k = kit();
	vector<Note> notes, leads; Buf L(n), R(n), drums(n), snare(n), kick(n), wetty(n), bass(n), duck(n, 1.f), synL(n), synR(n);
	mt19937 r(9); uniform_real_distribution<double> u(-1, 1);
	auto put = [&](Buf &to, const Buf &s, double at, double v) { size_t a = llround(at * SR); for (size_t i = 0; i < s.size(); i++) to[(a + i) % n] += s[i] * v; };
	auto stomp = [&](double at, double v) {   // a new kick cuts the previous one short, or fast runs turn to mud
		size_t a = llround(at * SR); for (size_t i = 0; i < 20000; i++) kick[(a + i) % n] *= i < 90 ? 1 - i / 90.0 : 0;
		put(kick, k.kick, at, v);
	};
	auto parse = [&](const string &line, double at, vector<Note> &to) {
		auto v = split(line); if (v.size() % 16) { fprintf(stderr, "%s: a bar has %zu steps: %s\n", g.name.c_str(), v.size(), line.c_str()); exit(1); }
		vector<int> hits;
		for (size_t i = 0; i < v.size(); i++) {
			if (v[i] == "." || v[i] == "-") continue;
			size_t j = i + 1; while (j < v.size() && v[j] == ".") j++;
			bool chug = isdigit(v[i][0]);
			to.push_back({at + i * step, (j - i) * step, chug ? '0' : v[i][0], stoi(chug ? v[i] : v[i].substr(1))}); hits.push_back(i);
		}
		return hits;
	};
	int bar = 0;
	for (auto &p : g.parts) for (int rep = 0; rep < p.times; rep++) for (size_t b = 0; b < p.riff.size(); b++, bar++) {
		double at = bar * 16 * step; vector<Note> here; auto hits = parse(p.riff[b], at, here);
		if (p.guitar) notes.insert(notes.end(), here.begin(), here.end());
		// Bass: a dirty saw and a clean low sine under every note of the guitar
		for (auto &m : here) {
			double hz = g.root * pow(2, m.semi / 12.0); if (m.kind == 'h') hz = g.root; while (hz < 38) hz *= 2;
			double len = m.kind == '0' ? min(m.len * 0.85, 0.26) : m.len * 0.97, lp = 0; size_t a = llround(m.at * SR);
			for (size_t i = 0; i < size_t(len * SR); i++) {
				double t = i / SR, e = min(1.0, t * 400) * min(1.0, (len - t) * 150) * (0.55 + 0.45 * exp(-t * 6));
				double saw = 2 * fmod(t * hz, 1.0) - 1 + 2 * fmod(t * hz * 1.004, 1.0) - 1;
				lp += (saw - lp) * (0.05 + 0.16 * exp(-t * 14));
				bass[(a + i) % n] += (tanh(lp * 2.8) * 0.42 + sin(PI2 * hz * t) * 0.6) * e;
			}
		}
		bool last = rep == p.times - 1 && b == p.riff.size() - 1;
		if (p.kick == "=") for (int h : hits) stomp(at + h * step, 1);
		for (int i = 0; i < 16; i++) {
			double t = at + i * step, human = t + fabs(u(r)) * 0.002;
			auto hit = [&](const string &s) { char c = s.empty() ? '-' : s[(b * 16 + i) % s.size()]; return c == 'x' ? 1.0 : c == 'o' ? 0.5 : 0.0; };
			bool fill = last && i >= 12 && !p.snare.empty();
			if (p.kick != "=" && hit(p.kick) > 0) stomp(t, hit(p.kick));
			if (fill) { put(snare, i % 2 ? k.tom : k.snare, human, 0.75 + 0.06 * (i - 12)); continue; }
			if (hit(p.snare) > 0) put(snare, k.snare, human, hit(p.snare) * (0.95 + 0.05 * u(r)));
			if (hit(p.hat) > 0) put(drums, hit(p.hat) == 1 && i % 8 == 0 ? k.open : k.hat, human, (0.26 + 0.05 * u(r)) * (0.5 + 0.5 * hit(p.hat)));
			if (hit(p.crash) > 0) put(drums, k.crash, human, 0.34);
		}
		if (rep == 0 && b == 0) { put(drums, k.crash, at, 0.42); put(bass, k.boom, at, 0.55); }
		if (!p.lead.empty()) { auto v = split(p.lead); string one; for (int i = 0; i < 16; i++) one += v[((rep * p.riff.size() + b) * 16 + i) % v.size()] + " "; if (one[0] == '.') one[0] = '-'; parse(one, at, leads); }
		// Synths: "arp" a biting sequence, "growl" a talking bass, "choir" slow voices above
		for (int i = 0; i < 16 && !p.synth.empty(); i++) {
			double t0 = at + i * step; size_t a = llround(t0 * SR);
			int base = here.empty() ? 0 : 0; for (auto &m : here) if (m.at <= t0 + 1e-6) base = m.semi;
			if (p.synth.find("arp") != string::npos) {
				static const int seq[] = {0, 0, 12, 0, 13, 0, 12, 7, 0, 0, 15, 0, 13, 12, 0, 8};
				double hz = g.root * 2 * pow(2, seq[i] / 12.0); while (hz < 80) hz *= 2; double z1 = 0, z2 = 0, open = 0.04 + 0.22 * (0.5 - 0.5 * cos(PI2 * (bar + i / 16.0) / 8));
				for (size_t j = 0; j < size_t(step * 1.6 * SR); j++) { double t = j / SR, x = (fmod(t * hz, 1.0) < 0.35 ? 1 : -1) + 2 * fmod(t * hz * 1.006, 1.0) - 1; double c = open + 0.3 * exp(-t * 30); z1 += (x - z1) * c; z2 += (z1 - z2) * c;
					double v = tanh(z2 * 2.2) * exp(-t * 11) * min(1.0, t * 900) * 0.24; (i % 2 ? synL : synR)[(a + j) % n] += v; (i % 2 ? synR : synL)[(a + j) % n] += v * 0.45; }
			}
			if (p.synth.find("growl") != string::npos && i % 4 == 0) {
				Biquad f1, f2; double hz = g.root * 2;
				for (size_t j = 0; j < size_t(step * 4 * SR); j++) { double t = j / SR, w = 0.5 - 0.5 * cos(PI2 * t / (step * (i % 8 ? 2 : 4)));
					if (j % 32 == 0) { double x1 = f1.x, y1 = f1.y, x2 = f2.x, y2 = f2.y; f1 = Biquad::make('b', 250 + 750 * w, 4, 0, SR); f2 = Biquad::make('b', 900 + 1700 * w, 5, 0, SR); f1.x = x1; f1.y = y1; f2.x = x2; f2.y = y2; }
					double x = sin(PI2 * hz * t + 5 * w * sin(PI2 * hz * 1.0 * t) + 2 * sin(PI2 * hz * 3.01 * t)); double v = tanh(3 * (f1(x) * 1.3 + f2(x))) * min(1.0, t * 300) * min(1.0, (step * 4 - t) * 300) * 0.24;
					synL[(a + j) % n] += v; synR[(a + j) % n] += v; }
			}
			if (p.synth.find("choir") != string::npos && i % 8 == 0) {
				double len = step * 8; static const int ch[] = {24, 27, 31, 36};
				for (int v = 0; v < 4; v++) for (int det = -1; det <= 1; det++) { double hz = g.root * pow(2, (ch[v] + (base > 6 ? base - 12 : base) + det * 0.09) / 12), z = 0, z2 = 0, ph = 0.31 * v + 0.17 * det + 1;
					for (size_t j = 0; j < size_t((len + 0.25) * SR); j++) { double t = j / SR; ph += hz * (1 + 0.004 * sin(PI2 * 5.2 * t + v)) / SR; double x = 2 * fmod(ph, 1.0) - 1; z += (x - z) * 0.11; z2 += (z - z2) * 0.11; double w = z2 * min(1.0, t * 9) * min(1.0, max(0.0, len + 0.25 - t) * 4) * 0.055; (det < 0 ? synL : det > 0 ? synR : (v % 2 ? synL : synR))[(a + j) % n] += w; wetty[(a + j) % n] += w * 0.5; } }
			}
		}
	}
	Buf g1, g2, g3, g4, ld; vector<thread> th;
	th.emplace_back([&] { g1 = guitar(notes, g.root, n, 1, false); }); th.emplace_back([&] { g2 = guitar(notes, g.root, n, 2, false); });
	th.emplace_back([&] { ld = guitar(leads, g.root * 4, n, 7, true); }); for (auto &t : th) t.join();
	double e = 0; for (size_t i = 0; i < 2 * n; i++) { e = max(fabs((double)kick[i % n]), e * 0.9996); duck[i % n] = 1 - 0.5 * min(1.0, e); }
	size_t echo = llround(step * 3 * SR);
	for (size_t i = 0; i < n; i++) wetty[i] += snare[i] * 0.55 + ld[i] * 0.5 + drums[i] * 0.12;
	room(wetty, L, R, 1.15, 0.5);
	Biquad lowcut[2] = {Biquad::make('h', 30, 0.7, 0, SR), Biquad::make('h', 30, 0.7, 0, SR)}, air[2] = {Biquad::make('p', 9000, 0.6, 2.5, SR), Biquad::make('p', 9000, 0.6, 2.5, SR)};
	double sum = 0; vector<double> out(2 * n);
	for (int pass = 0; pass < 2; pass++) for (size_t i = 0; i < n; i++) {
		double mid = kick[i] * 0.95 + snare[i] * 0.72 + bass[i] * 0.42 * duck[i] + ld[i] * 0.62, d = 0.6 + 0.4 * duck[i], e1 = ld[(i + n - echo) % n] * 0.2, e2 = ld[(i + n - 2 * echo) % n] * 0.15;
		double l = mid + drums[i] * 0.95 + (g1[i] * 0.95 + g2[i] * 0.12 + synL[i]) * d + L[i] + e1, q = mid + drums[(i + n - 90) % n] * 0.95 + (g2[i] * 0.95 + g1[i] * 0.12 + synR[i]) * d + R[i] + e2;
		l = air[0](lowcut[0](l)); q = air[1](lowcut[1](q));
		if (pass) { out[2 * i] = l; out[2 * i + 1] = q; sum += l * l + q * q; }
	}
	double gain = 0.30 / sqrt(sum / (2 * n)); vector<int16_t> pcm(2 * n); double peak = 0, rms = 0;
	for (size_t i = 0; i < 2 * n; i++) { double v = tanh(out[i] * gain * 1.15) * 0.92; peak = max(peak, fabs(v)); rms += v * v; pcm[i] = int16_t(v * 32767); }
	FILE *f = fopen((g.name + ".wav").c_str(), "wb"); uint32_t bytes = pcm.size() * 2, x; uint16_t h;
	auto w4 = [&](uint32_t v) { x = v; fwrite(&x, 4, 1, f); }; auto w2 = [&](uint16_t v) { h = v; fwrite(&h, 2, 1, f); };
	fwrite("RIFF", 1, 4, f); w4(36 + bytes); fwrite("WAVEfmt ", 1, 8, f); w4(16); w2(1); w2(2); w4(44100); w4(44100 * 4); w2(4); w2(16); fwrite("data", 1, 4, f); w4(bytes); fwrite(pcm.data(), 1, bytes, f); fclose(f);
	printf("%s: %d bars, %.1f s, peak %.2f, loudness %.1f dB\n", g.name.c_str(), bars, n / SR, peak, 10 * log10(rms / (2 * n)));
}

const string BACK = "----x-------x---", HALF = "--------x-------", EIGHTH = "x-o-x-o-x-o-x-o-", RUN = "xxxxxxxxxxxxxxxx", BLAST = "--x---x---x---x-";

int main() {
	vector<Song> songs = {
	{"eviction", 122, 41.2, {
		{2, {"0 . . 0 . . 0 . . 0 . . 0 . 0 .", "0 . . 0 . . 0 . . 0 . . P1 . . ."}, "x---------------", "", "o-o-o-o-o-o-o-o-", "", "", "arp", false},
		{4, {"0 . 0 0 - 0 P1 . 0 0 - 0 P3 . P1 .", "0 . 0 0 - 0 P6 . P5 . . - 0 0 0 0"}, "=", BACK, EIGHTH, "", "", ""},
		{2, {"0 . 0 0 - 0 P1 . 0 0 - 0 P3 . P1 .", "0 . 0 0 - 0 h12 . . . . - 0 0 1 3"}, "=", BACK, EIGHTH, "x---------------", "", "arp"},
		{2, {"P0 . . . . . . . . . 0 0 P1 . 0 0", "P3 . . . . . . . P1 . . . 0 0 0 0", "P0 . . . . . . . . . 0 0 P8 . 0 0", "P6 . . . P5 . . . P1 . . . 0 0 0 0"}, "x--xx-x-x--xx-xx", BACK, "x---x---x---x---", "x-------",
			"s12 . . . . . s13 . s12 . . . s7 . . . s15 . . . . . s13 . s12 . . . . . . . s12 . . . . . s15 . s19 . . . s20 . . . s18 . . . s17 . . . s13 . . . s12 . . .", ""},
		{4, {"0 . - 0 . - 0 . - 0 . - P1 . - 0", "0 . - 0 . - 0 . - 0 . - h7 . . ."}, "=", HALF, "x---x---x---x---", "", "", "growl"},
		{2, {"0 0 0 - 0 0 0 - P1 . 0 0 P3 . P1 .", "0 0 0 - 0 0 0 - P6 . P5 . P3 . P1 ."}, "=", BACK, EIGHTH, "x---------------", "", "arp"},
		{2, {"P0 . . . . . . . . . 0 0 P1 . 0 0", "P3 . . . . . . . P1 . . . 0 0 0 0", "P0 . . . . . . . . . 0 0 P8 . 0 0", "P6 . . . P5 . . . P1 . . . 0 0 0 0"}, RUN, BACK, "x---x---x---x---", "x-------",
			"s24 . . . s20 . . . s19 . . . s15 . s13 . s12 . . . . . . . s13 . s15 . s13 . s12 . s24 . . . s25 . . . s24 . . . s20 . s19 . s18 . . . s17 . . . s13 . . . s12 . . .", "arp"}}},
	{"foreclosure", 172, 43.65, {
		{4, {"0 . 0 0 0 . 0 0 0 . 0 0 P1 . P3 ."}, "=", "", "x---x---x---x---", "", "", ""},
		{4, {"0 . 0 0 0 . 0 0 P1 . 0 0 P3 . P1 .", "0 . 0 0 0 . 0 0 P6 . P5 . P3 . P1 ."}, RUN, BACK, EIGHTH, "", "", ""},
		{2, {"P0 . . . 0 0 0 0 P3 . . . 0 0 0 0", "P5 . . . 0 0 0 0 P6 . P5 . P3 . P1 .", "P0 . . . 0 0 0 0 P8 . . . 0 0 0 0", "P7 . . . P6 . . . P3 . . . P1 . . ."}, RUN, BLAST, "x-x-x-x-x-x-x-x-", "x-------x-------", "", ""},
		{2, {"0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0", "3 3 3 3 3 3 3 3 1 1 1 1 1 1 1 1", "0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0", "6 6 6 6 5 5 5 5 3 3 3 3 1 1 1 1"}, RUN, BACK, "x---x---x---x---", "x---------------",
			"s12 s15 s19 s15 s12 s15 s19 s15 s12 s15 s20 s15 s12 s15 s20 s15 s15 s18 s22 s18 s15 s18 s22 s18 s13 s17 s20 s17 s13 s17 s20 s17 s24 s19 s15 s19 s24 s19 s15 s19 s25 s20 s15 s20 s25 s20 s15 s20 s18 s22 s25 s22 s17 s20 s24 s20 s15 s18 s22 s18 s13 s17 s20 s17", ""},
		{4, {"0 . . 0 - . 0 . . 0 - . P1 . . .", "0 . . 0 - . 0 . . 0 - . h12 . . ."}, "=", HALF, "x---x---x---x---", "", "", "arp growl"},
		{4, {"0 . 0 0 0 . 0 0 P1 . 0 0 P3 . P1 .", "0 . 0 0 0 . 0 0 P6 . P5 . P3 . P1 ."}, RUN, BACK, EIGHTH, "x---------------", "", "arp"},
		{2, {"P0 . . . . . . . . . . . . . . .", "P8 . . . . . . . . . . . . . . .", "P3 . . . . . . . . . . . . . . .", "P1 . . . . . . . 0 0 0 0 0 0 0 0"}, RUN, BLAST, "x-x-x-x-x-x-x-x-", "x-------",
			"s24 . . . . . . . s22 . . . s19 . . . s20 . . . . . . . s24 . . . s20 . . . s27 . . . . . . . s25 . . . s22 . . . s25 . . . s24 . . . s20 . . . s19 . . .", "choir"}}},
	{"landlord", 96, 36.7, {
		{1, {"P0 . . . . . . . . . . . . . . .", "P1 . . . . . . . . . . . . . . .", "P0 . . . . . . . . . . . . . . .", "P1 . . . . . . . P6 . . . . . . ."}, "x---------x-----", "", "", "x-------", "", "choir"},
		{4, {"0 0 - 0 . - 0 0 - 0 . - P1 . . .", "0 0 - 0 . - 0 0 - h7 . . . . 0 0"}, "=", HALF, "x---x---x---x---", "", "", ""},
		{2, {"0 0 - 0 . - 0 0 - 0 . - P1 . . .", "0 0 - 0 . - 0 0 - P6 . . P5 . 0 0"}, "=", HALF, "x---x---x---x---", "x-------", "", "choir"},
		{4, {"0 0 0 0 0 0 - - P1 . - - P3 . P1 .", "0 0 0 0 0 0 - - P7 . P6 . - 0 0 0"}, "=", BACK, EIGHTH, "", "", "growl"},
		{1, {"P0 . . . . . 0 0 P3 . . . . . 0 0", "P6 . . . . . 0 0 P5 . . . P1 . . .", "P0 . . . . . 0 0 P8 . . . . . 0 0", "P7 . . . . . 0 0 P6 . . . P1 . . ."}, "x-xx--xxx-xx--xx", HALF, "x---x---x---x---", "x-------",
			"s12 . . . . . . . s15 . . . . . s13 . s18 . . . . . . . s17 . . . s13 . . . s12 . . . . . . . s20 . . . . . s24 . s19 . . . . . . . s18 . . . s13 . . .", "choir"},
		{1, {"P0 . . . . . 0 0 P3 . . . . . 0 0", "P6 . . . . . 0 0 P5 . . . P1 . . .", "P0 . . . . . 0 0 P8 . . . . . 0 0", "P7 . . . . . 0 0 P6 . . . P1 . . ."}, RUN, BACK, "x---x---x---x---", "x-------",
			"s24 . . s20 . . s19 . . s15 . . s13 . s12 . s18 . . s22 . . s25 . s24 . . . s20 . . . s24 . . s27 . . s24 . s20 . . s24 . . s27 . s31 . . . . . . . s30 . . . s25 . . .", "choir"},
		{4, {"0 . - . 0 . - . 0 0 0 0 P1 . . .", "0 . - . 0 . - . h12 . . . 0 0 0 0"}, "=", HALF, "x---x---x---x---", "x---------------", "", "arp growl"}}}};
	vector<thread> th; for (auto &s : songs) th.emplace_back(render, s); for (auto &t : th) t.join();
}
