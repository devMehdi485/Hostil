import { randomInt } from 'node:crypto';
import type { ResilientBrain } from './ai/brain.js';
import type { Db } from './db.js';
import { Room } from './room.js';

/** Sans voyelles : aucun mot gênant possible, et pas de confusion entre I, L, O et les chiffres. */
const LETTERS = 'BCDFGHJKMNPQRSTVWXZ';
const AWKWARD = /NTM|FDP|PTN|TG|KKK|PD|SS|CNN|WC/;

export class Rooms {
  private rooms = new Map<string, Room>();
  private sweeper: NodeJS.Timeout;

  constructor(private db: Db, private brain: ResilientBrain) {
    this.sweeper = setInterval(() => this.sweep(), 30_000);
    this.sweeper.unref();
  }

  get size() {
    return this.rooms.size;
  }

  get(code: string) {
    return this.rooms.get(code.trim().toUpperCase());
  }

  create(creatorId: string, settings: Room['settings']): Room {
    // Un joueur n'a qu'un salon ouvert à la fois.
    for (const r of this.rooms.values()) if (r.creatorId === creatorId && r.phase === 'lobby') r.close('closed');
    let code: string;
    do code = Array.from({ length: 4 }, () => LETTERS[randomInt(LETTERS.length)]).join('');
    while (this.rooms.has(code) || AWKWARD.test(code));
    const room = new Room(code, creatorId, settings, { db: this.db, brain: this.brain, onClose: (r) => this.rooms.delete(r.code) });
    this.rooms.set(code, room);
    return room;
  }

  private sweep(now = Date.now()) {
    for (const r of this.rooms.values()) {
      const idle = now - r.lastActivity;
      if ((r.connectedCount() === 0 && idle > 10 * 60_000) || ((r.phase === 'lobby' || r.phase === 'podium') && idle > 45 * 60_000)) r.close('expired');
    }
  }

  closeAll() {
    clearInterval(this.sweeper);
    for (const r of [...this.rooms.values()]) r.close('closed');
  }
}
