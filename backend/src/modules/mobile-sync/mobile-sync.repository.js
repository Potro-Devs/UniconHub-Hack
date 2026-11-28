export function createDeliveryRepository(db) {
  return {
    find(actor, delivery) {
      return db.prepare('SELECT request_hash, response_status, response_json FROM mobile_delivery_receipts WHERE actor_key = ? AND route = ? AND mutation_key = ?')
        .get(actor, delivery.route, delivery.key);
    },
    save(actor, delivery, status, json) {
      db.prepare('INSERT INTO mobile_delivery_receipts (actor_key, route, mutation_key, request_hash, response_status, response_json) VALUES (?, ?, ?, ?, ?, ?)')
        .run(actor, delivery.route, delivery.key, delivery.requestHash, status, json);
    },
    canReplay(auth, delivery) {
      if (delivery.kind === 'student') {
        return auth.role === 'student' && Boolean(db.prepare(`SELECT 1 FROM assignment_targets t
          JOIN assignments a ON a.id = t.assignment_id JOIN groups g ON g.id = a.group_id
          JOIN group_enrollments e ON e.group_id = g.id AND e.student_id = t.student_id
          WHERE a.id = ? AND t.student_id = ? AND g.id = ? AND g.school_id = ? AND e.status = 'active'`)
          .get(delivery.targetId, Number(auth.sub), Number(auth.groupId), Number(auth.schoolId)));
      }
      if (auth.role !== 'teacher') return false;
      return Boolean(delivery.kind === 'assignment'
        ? db.prepare('SELECT 1 FROM groups WHERE id = ? AND teacher_id = ? AND school_id = ?').get(delivery.targetId, Number(auth.sub), Number(auth.schoolId))
        : db.prepare('SELECT 1 FROM assignments a JOIN groups g ON g.id = a.group_id WHERE a.id = ? AND g.teacher_id = ? AND g.school_id = ?')
          .get(delivery.targetId, Number(auth.sub), Number(auth.schoolId)));
    },
  };
}
