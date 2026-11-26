<?php
declare(strict_types=1);

/** Demo data for Barangay Sicsican. Passwords: admin = "admin", everyone else = "1234". */
function taskko_seed(PDO $pdo): void
{
    $ago = fn(string $rel) => date('Y-m-d H:i:s', strtotime($rel));
    $ins = function (string $table, array $row) use ($pdo): int {
        $cols = implode(',', array_keys($row));
        $marks = implode(',', array_fill(0, count($row), '?'));
        $pdo->prepare("INSERT INTO $table ($cols) VALUES ($marks)")->execute(array_values($row));
        return (int)$pdo->lastInsertId();
    };

    // Categories (from the case study)
    $cats = [
        'Home Maintenance & Repairs' => 'AC cleaning, plumbing, minor electrical, carpentry',
        'Domestic & Household Help'  => 'Deep cleaning, laundry, lawn mowing, yard clearing',
        'Errands & Deliveries'       => 'Grocery runs, bill payments, document pickups',
        'Skill-Based Gigs'           => 'PC/phone troubleshooting, tutoring, event setup, design',
    ];
    // 36 more service categories so the catalog covers everyday barangay needs.
    $extraCats = [
        'Pest Control' => 'Termites, cockroaches, rats and mosquitoes',
        'Pet Care' => 'Grooming, feeding, dog walking',
        'Gardening & Landscaping' => 'Garden design, planting, pruning',
        'Moving & Hauling' => 'Furniture moving, loading and unloading',
        'Vehicle Care & Washing' => 'Car and tricycle washing, waxing',
        'Motorcycle Repair' => 'Tune-ups, tire and chain repair',
        'Welding & Metalwork' => 'Gates, grills, railings, repairs',
        'Masonry & Tiling' => 'Concrete work, tile and floor installation',
        'Roofing & Waterproofing' => 'Roof leaks, gutters, sealants',
        'Glass & Window Repair' => 'Window panes, jalousies, screens',
        'Locksmith & Keys' => 'Key duplication, lock repair and replacement',
        'Furniture Assembly' => 'Cabinets, beds, shelves and tables',
        'Sewing & Tailoring' => 'Alterations, uniforms, curtains',
        'Catering & Food Prep' => 'Party food and handaan catering',
        'Baking & Pastry' => 'Cakes, breads, kakanin to order',
        'Water Delivery' => 'Refilling and delivery of drinking water',
        'Gas Tank Delivery' => 'LPG refill pickup and delivery',
        'Childcare & Babysitting' => 'Short-term supervision of children',
        'Elder Care' => 'Companionship and light assistance',
        'Photography & Video' => 'Events, portraits, short videos',
        'Tutoring & Review' => 'Grade-school and high-school tutoring',
        'Computer & Internet Setup' => 'Wi-Fi routers, printers, PCs',
        'CCTV & Security Install' => 'Cameras, alarms, gate sensors',
        'Solar & Electrical Upgrade' => 'Panel boards, solar lights, rewiring',
        'Event Hosting & Emcee' => 'Programs, fiestas, birthdays',
        'Sound System Setup' => 'Speakers, microphones, lights',
        'Tarpaulin & Printing' => 'Layout and printing of tarpaulins and flyers',
        'Livestock & Poultry Care' => 'Feeding and cleaning of pens and coops',
        'Farm Labor & Harvest' => 'Planting and harvesting help',
        'Fishing & Boat Help' => 'Boat checks, net mending, engine help',
        'Tricycle & Transport' => 'Special trips and passenger service',
        'Waste Hauling & Clean-up' => 'Garden waste, debris, clearing',
        'Painting & Murals' => 'Wall murals, signage, sign painting',
        'Massage & Wellness' => 'Home massage and hilot',
        'Hair & Beauty Services' => 'Haircuts, styling, manicure',
        'Translation & Documentation' => 'Document drafting, forms, translation',
    ];
    $cat = [];
    foreach ($cats + $extraCats as $name => $desc) {
        $cat[$name] = $ins('categories', ['name' => $name, 'description' => $desc]);
    }
    [$REP, $DOM, $ERR, $GIG] = array_slice(array_values($cat), 0, 4);

    $skillsByCat = [
        $REP => ['Plumbing', 'Electrical Wiring', 'Aircon Cleaning', 'Carpentry', 'Painting', 'Appliance Installation'],
        $DOM => ['Deep Cleaning', 'Laundry', 'Lawn & Yard Care', 'Cooking'],
        $ERR => ['Grocery Runs', 'Deliveries', 'Bill Payments'],
        $GIG => ['PC & Phone Repair', 'Tutoring', 'Graphic Design', 'Event Setup'],
        $cat['Pest Control'] => ['Pest Extermination'],
        $cat['Pet Care'] => ['Pet Grooming', 'Dog Walking'],
        $cat['Gardening & Landscaping'] => ['Garden Landscaping'],
        $cat['Moving & Hauling'] => ['Furniture Moving'],
        $cat['Vehicle Care & Washing'] => ['Car Wash'],
        $cat['Motorcycle Repair'] => ['Motorcycle Tune-up'],
        $cat['Welding & Metalwork'] => ['Welding'],
        $cat['Masonry & Tiling'] => ['Masonry', 'Tile Installation'],
        $cat['Roofing & Waterproofing'] => ['Roof Repair'],
        $cat['Glass & Window Repair'] => ['Window Repair'],
        $cat['Locksmith & Keys'] => ['Locksmithing'],
        $cat['Furniture Assembly'] => ['Furniture Assembly'],
        $cat['Sewing & Tailoring'] => ['Tailoring'],
        $cat['Catering & Food Prep'] => ['Catering'],
        $cat['Baking & Pastry'] => ['Baking'],
        $cat['Water Delivery'] => ['Water Delivery'],
        $cat['Childcare & Babysitting'] => ['Babysitting'],
        $cat['Elder Care'] => ['Elder Care Companion'],
        $cat['Photography & Video'] => ['Photography', 'Video Editing'],
        $cat['Computer & Internet Setup'] => ['Internet Setup'],
        $cat['CCTV & Security Install'] => ['CCTV Installation'],
        $cat['Event Hosting & Emcee'] => ['Emceeing'],
        $cat['Sound System Setup'] => ['Sound System Operation'],
        $cat['Tarpaulin & Printing'] => ['Tarpaulin Printing'],
        $cat['Livestock & Poultry Care'] => ['Poultry Care'],
    ];
    $skill = [];
    foreach ($skillsByCat as $cid => $names) {
        foreach ($names as $n) $skill[$n] = $ins('skills', ['category_id' => $cid, 'name' => $n]);
    }

    // Users
    $pw = password_hash('1234', PASSWORD_DEFAULT);
    $user = function (string $first, string $last, string $email, string $role, string $purok, string $about = '', string $phone = '', ?string $pass = null) use ($ins, $pw, $ago) {
        return $ins('users', [
            'first_name' => $first, 'last_name' => $last, 'email' => $email,
            'password_hash' => $pass ?? $pw, 'role' => $role, 'phone' => $phone,
            'purok' => $purok, 'about' => $about, 'is_active' => 1, 'created_at' => $ago('-60 days'),
        ]);
    };
    $admin = $user('Brgy.', 'Admin', 'admin@sicsican.ph', 'admin', 'Barangay Hall', 'Barangay Sicsican TaskKo administrator.', '09170000000', password_hash('admin', PASSWORD_DEFAULT));
    $maria = $user('Maria', 'Reyes', 'maria@sicsican.ph', 'client', 'Purok 3', 'Working parent and homeowner.', '09171234567');
    $juan  = $user('Juan', 'Dela Cruz', 'juan@sicsican.ph', 'worker', 'Purok 2', 'Experienced plumber and electrician with 5+ years in the community.', '09181112222');
    $carlo = $user('Carlo', 'Bueno', 'carlo@sicsican.ph', 'worker', 'Purok 4', 'Fast and reliable errand runner. Has a motorcycle for quick deliveries.', '09182223333');
    $pedro = $user('Pedro', 'Santos', 'pedro@sicsican.ph', 'worker', 'Purok 1', 'Skilled carpenter, also does painting and minor repairs.', '09183334444');
    $rolly = $user('Rolly', 'Manalo', 'rolly@sicsican.ph', 'worker', 'Purok 3', 'Licensed electrician, specializes in fan and appliance installation.', '09184445555');
    $bong  = $user('Bong', 'Torres', 'bong@sicsican.ph', 'worker', 'Purok 5', 'Flexible worker — errands, cleaning and general household tasks.', '09185556666');
    $ana   = $user('Ana', 'Reyes', 'ana@sicsican.ph', 'worker', 'Purok 2', 'Professional housekeeper with excellent reviews from Sicsican residents.', '09186667777');
    $lita  = $user('Lita', 'Mendoza', 'lita@sicsican.ph', 'client', 'Purok 1');
    $rosa  = $user('Rosa', 'Villanueva', 'rosa@sicsican.ph', 'client', 'Purok 4');
    $tony  = $user('Tony', 'Cruz', 'tony@sicsican.ph', 'client', 'Purok 2', 'Owner of a small sari-sari store.');
    $nena  = $user('Nena', 'Castro', 'nena@sicsican.ph', 'client', 'Purok 5');

    // 15 more clients and 18 more workers (45 users in total).
    $clients = [$maria, $lita, $rosa, $tony, $nena];
    foreach ([['Elena', 'Garcia'], ['Ramon', 'Aquino'], ['Corazon', 'Bautista'], ['Jose', 'Ramos'], ['Teresita', 'Flores'],
              ['Mario', 'Navarro'], ['Gloria', 'Santiago'], ['Danilo', 'Pascual'], ['Luz', 'Domingo'], ['Ernesto', 'Lopez'],
              ['Marites', 'Salazar'], ['Rodel', 'Aguilar'], ['Cecilia', 'Padilla'], ['Arnel', 'Soriano'], ['Dolores', 'Ocampo']] as $i => [$f, $l]) {
        $clients[] = $user($f, $l, strtolower($f) . '@sicsican.ph', 'client', 'Purok ' . (($i % 5) + 1), '', sprintf('0917%07d', 3000100 + $i * 37));
    }
    $workers = [$juan, $carlo, $pedro, $rolly, $bong, $ana];
    $newWorkers = [];
    foreach ([['Ricardo', 'Fernandez'], ['Allan', 'Hernandez'], ['Jomar', 'Dizon'], ['Leo', 'Estrada'], ['Mark', 'Valdez'],
              ['Nilo', 'Cabrera'], ['Eddie', 'Mercado'], ['Randy', 'Gutierrez'], ['Jun', 'Panganiban'], ['Aldrin', 'Robles'],
              ['Benjie', 'Lacson'], ['Marlon', 'Rivera'], ['Edwin', 'Tolentino'], ['Gina', 'Marquez'], ['Joy', 'Dominguez'],
              ['Susan', 'Abad'], ['Rhea', 'Villar'], ['Cherry', 'Alvarez']] as $i => [$f, $l]) {
        $newWorkers[] = $user($f, $l, strtolower($f) . '@sicsican.ph', 'worker', 'Purok ' . (($i % 5) + 1), 'Available for odd jobs around Barangay Sicsican.', sprintf('0918%07d', 4000100 + $i * 41));
    }
    $workers = array_merge($workers, $newWorkers);

    // Worker skills (original six workers, then two skills each for the rest)
    $workerSkills = [
        $juan  => ['Plumbing', 'Electrical Wiring', 'Aircon Cleaning'],
        $carlo => ['Grocery Runs', 'Deliveries', 'Bill Payments'],
        $pedro => ['Carpentry', 'Painting'],
        $rolly => ['Electrical Wiring', 'Appliance Installation'],
        $bong  => ['Grocery Runs', 'Deep Cleaning', 'Lawn & Yard Care'],
        $ana   => ['Deep Cleaning', 'Laundry', 'Cooking'],
    ];
    $extraSkillNames = array_slice(array_keys($skill), 17);   // the 28 new skills
    foreach ($newWorkers as $i => $uid) {
        $names = [$extraSkillNames[$i], $extraSkillNames[($i + 14) % 28]];
        if ($i >= 11) array_pop($names);                        // 11 workers with two skills, 7 with one
        $workerSkills[$uid] = $names;
    }
    $skillCat = [];
    foreach ($skillsByCat as $cid => $names) foreach ($names as $n) $skillCat[$skill[$n]] = $cid;
    $catWorkers = [];
    foreach ($workerSkills as $uid => $names) {
        foreach ($names as $n) {
            $ins('worker_skills', ['user_id' => $uid, 'skill_id' => $skill[$n]]);
            $catWorkers[$skillCat[$skill[$n]]][] = $uid;
        }
    }

    // Barangay verification. Earlier rejected attempts first, so the latest row per worker is the current status.
    $n = 1;
    $idNo = fn($k) => sprintf('PSN-%04d-%04d', 1200 + $k, 3400 + $k);
    foreach ($newWorkers as $uid) {
        $ins('verifications', [
            'user_id' => $uid, 'id_type' => 'Student ID', 'id_number' => 'STU-' . (7000 + $uid), 'clearance_no' => sprintf('BC-SIC-2025-%03d', $n++),
            'status' => 'rejected', 'remarks' => 'ID not accepted - please submit a government-issued ID',
            'reviewed_by' => $admin, 'submitted_at' => $ago('-58 days'), 'reviewed_at' => $ago('-57 days'),
        ]);
    }
    $n = 1;
    $verified = [];
    foreach ($workers as $k => $uid) {
        $pendingNow  = in_array($uid, [$bong, $newWorkers[11], $newWorkers[16]], true);   // Bong, Marlon, Rhea
        $rejectedNow = $uid === $newWorkers[12];                                          // Edwin
        if ($uid === $bong) {
            $ins('verifications', ['user_id' => $bong, 'id_type' => "Driver's License", 'id_number' => 'D02-19-004512',
                'clearance_no' => 'BC-SIC-2026-019', 'status' => 'pending', 'remarks' => null,
                'reviewed_by' => null, 'submitted_at' => $ago('-1 day'), 'reviewed_at' => null]);
            continue;
        }
        $status = $pendingNow ? 'pending' : ($rejectedNow ? 'rejected' : 'approved');
        $ins('verifications', [
            'user_id' => $uid, 'id_type' => 'PhilSys National ID', 'id_number' => $idNo($n),
            'clearance_no' => sprintf('BC-SIC-2026-%03d', $n), 'status' => $status,
            'remarks' => $status === 'approved' ? 'Clearance verified at Barangay Hall' : ($status === 'rejected' ? 'Clearance number not found in barangay records' : null),
            'reviewed_by' => $status === 'pending' ? null : $admin,
            'submitted_at' => $ago('-50 days'), 'reviewed_at' => $status === 'pending' ? null : $ago('-49 days'),
        ]);
        if ($status === 'approved') $verified[] = $uid;
        $n++;
    }
    $verified = array_values(array_filter($verified, fn($v) => true));
    $verified = array_merge(array_values(array_intersect($verified, [$juan, $carlo, $pedro, $rolly, $ana])), array_values(array_diff($verified, [$juan, $carlo, $pedro, $rolly, $ana])));

    // Tasks. A task is created open, receives its bids, and is then moved through the same
    // status steps the app uses (bidding -> in_progress -> completed), so the database triggers
    // validate the demo data exactly as they validate real use.
    $task = function (array $t, array $bids = []) use ($ins, $pdo, $ago) {
        $final = $t + ['assigned_worker_id' => null, 'agreed_price' => null, 'completed_at' => null, 'status' => 'open'];
        $row = $t + ['description' => '', 'location' => '', 'payment_method' => 'cash'];
        unset($row['status'], $row['assigned_worker_id'], $row['agreed_price'], $row['completed_at']);
        $id = $ins('tasks', $row + ['status' => 'open']);
        foreach ($bids as [$w, $amt, $msg, $status, $when]) {
            $ins('bids', ['task_id' => $id, 'worker_id' => $w, 'amount' => $amt, 'message' => $msg, 'status' => $status, 'created_at' => $ago($when)]);
        }
        $set = fn(string $sql, array $p) => $pdo->prepare($sql)->execute($p);
        switch ($final['status']) {
            case 'bidding':   $set("UPDATE tasks SET status = 'bidding' WHERE task_id = ?", [$id]); break;
            case 'cancelled': $set("UPDATE tasks SET status = 'cancelled' WHERE task_id = ?", [$id]); break;
            case 'in_progress':
            case 'completed':
                $set("UPDATE tasks SET status = 'in_progress', assigned_worker_id = ?, agreed_price = ? WHERE task_id = ?", [$final['assigned_worker_id'], $final['agreed_price'], $id]);
                if ($final['status'] === 'completed') {
                    $set("UPDATE tasks SET status = 'completed', completed_at = ? WHERE task_id = ?", [$final['completed_at'], $id]);
                }
        }
        return $id;
    };
    $bid = fn($w, $amt, $msg, $status, $when) => [$w, $amt, $msg, $status, $when];

    $t1 = $task(['client_id' => $maria, 'category_id' => $REP, 'title' => 'Fix leaking kitchen faucet', 'description' => 'Kitchen faucet has been dripping for 2 days. Need a plumber ASAP. I have a spare washer.', 'budget' => 350, 'urgency' => 'Today', 'location' => 'Purok 3', 'payment_method' => 'gcash', 'status' => 'bidding', 'created_at' => $ago('-5 hours')], [
        $bid($juan, 300, 'I can fix it today, tools ready.', 'pending', '-4 hours'),
        $bid($pedro, 320, 'Available this afternoon.', 'pending', '-3 hours'),
    ]);

    $t2 = $task(['client_id' => $lita, 'category_id' => $DOM, 'title' => 'General cleaning — 3-bedroom house', 'description' => 'Thorough cleaning of a 3-bedroom house. Mops and brooms provided by homeowner.', 'budget' => 500, 'urgency' => 'This week', 'location' => 'Purok 1', 'created_at' => $ago('-1 day')]);

    $t3 = $task(['client_id' => $maria, 'category_id' => $ERR, 'title' => 'Grocery run — Robinsons Place Palawan', 'description' => 'Pick up groceries from Robinsons. List will be shared via in-app chat.', 'budget' => 150, 'urgency' => 'Today', 'location' => 'Purok 3', 'status' => 'in_progress', 'assigned_worker_id' => $carlo, 'agreed_price' => 150, 'created_at' => $ago('-6 hours')], [
        $bid($carlo, 150, 'I pass by there every morning!', 'accepted', '-5 hours'),
    ]);

    $t4 = $task(['client_id' => $rosa, 'category_id' => $REP, 'title' => 'Paint front yard fence (8 m)', 'description' => 'Repaint wooden fence about 8 meters long. White paint will be provided by owner.', 'budget' => 600, 'urgency' => 'Flexible', 'location' => 'Purok 4', 'created_at' => $ago('-2 days')]);

    $t5 = $task(['client_id' => $tony, 'category_id' => $REP, 'title' => 'Repair two wooden chairs', 'description' => 'Two wooden chairs with loose legs. Simple carpentry work.', 'budget' => 200, 'urgency' => 'This week', 'location' => 'Purok 2', 'status' => 'in_progress', 'assigned_worker_id' => $pedro, 'agreed_price' => 200, 'created_at' => $ago('-2 days')], [
        $bid($pedro, 200, 'Can do it tomorrow morning.', 'accepted', '-2 days'),
    ]);

    $t6 = $task(['client_id' => $maria, 'category_id' => $DOM, 'title' => 'Mow front and back yard', 'description' => 'Grass is overgrown in both yards. Please bring your own mower or trimmer.', 'budget' => 250, 'urgency' => 'ASAP', 'location' => 'Purok 3', 'created_at' => $ago('-3 hours')]);

    $t7 = $task(['client_id' => $nena, 'category_id' => $DOM, 'title' => 'Set up small vegetable garden', 'description' => 'Help setting up a 2×3 m vegetable plot in the backyard. Seeds provided.', 'budget' => 400, 'urgency' => 'This week', 'location' => 'Purok 5', 'created_at' => $ago('-1 day')]);

    $t8 = $task(['client_id' => $maria, 'category_id' => $ERR, 'title' => 'Deliver documents to City Hall', 'description' => 'Deliver barangay documents to Puerto Princesa City Hall. Receipt required.', 'budget' => 200, 'urgency' => 'Today', 'location' => 'Purok 3', 'status' => 'completed', 'assigned_worker_id' => $carlo, 'agreed_price' => 200, 'created_at' => $ago('-12 days'), 'completed_at' => $ago('-11 days')], [
        $bid($carlo, 200, 'I can go there now.', 'accepted', '-12 days'),
    ]);

    $t9 = $task(['client_id' => $lita, 'category_id' => $REP, 'title' => 'Install ceiling fan in bedroom', 'description' => 'Install one ceiling fan. Ladder will be provided.', 'budget' => 450, 'urgency' => 'Tomorrow', 'location' => 'Purok 1', 'payment_method' => 'maya', 'status' => 'bidding', 'created_at' => $ago('-20 hours')], [
        $bid($rolly, 400, 'Done this many times, no problem.', 'pending', '-18 hours'),
    ]);

    $t10 = $task(['client_id' => $maria, 'category_id' => $REP, 'title' => 'Aircon cleaning (1.5 HP window type)', 'description' => 'Annual cleaning of bedroom aircon.', 'budget' => 550, 'urgency' => 'This week', 'location' => 'Purok 3', 'payment_method' => 'gcash', 'status' => 'completed', 'assigned_worker_id' => $juan, 'agreed_price' => 500, 'created_at' => $ago('-25 days'), 'completed_at' => $ago('-23 days')], [
        $bid($juan, 500, 'Includes chemical wash.', 'accepted', '-25 days'),
    ]);

    $t11 = $task(['client_id' => $lita, 'category_id' => $DOM, 'title' => 'Deep clean kitchen and bathroom', 'description' => 'Tiles, grout and sink deep clean.', 'budget' => 450, 'urgency' => 'This week', 'location' => 'Purok 1', 'status' => 'completed', 'assigned_worker_id' => $ana, 'agreed_price' => 450, 'created_at' => $ago('-9 days'), 'completed_at' => $ago('-8 days')], [
        $bid($ana, 450, 'I bring my own cleaning supplies.', 'accepted', '-9 days'),
    ]);

    $task(['client_id' => $rosa, 'category_id' => $GIG, 'title' => 'Fix slow Android phone', 'description' => 'Phone is very slow and storage is full. Need help cleaning it up and backing up photos.', 'budget' => 180, 'urgency' => 'Tomorrow', 'location' => 'Purok 4', 'created_at' => $ago('-7 hours')]);
    $task(['client_id' => $tony, 'category_id' => $GIG, 'title' => 'Design a tarpaulin for my sari-sari store', 'description' => 'Simple 3×2 ft tarpaulin layout with store name and prices. Print-ready file needed.', 'budget' => 300, 'urgency' => 'Flexible', 'location' => 'Purok 2', 'payment_method' => 'gcash', 'created_at' => $ago('-2 days')]);

    // Conversations and messages (original three, then the same helpers are reused below)
    $conv = fn($c, $w, $t, $when) => $ins('conversations', ['client_id' => $c, 'worker_id' => $w, 'task_id' => $t, 'created_at' => $ago($when)]);
    $msg = fn($cv, $from, $body, $when, $read = 1) => $ins('messages', ['conversation_id' => $cv, 'sender_id' => $from, 'body' => $body, 'is_read' => $read, 'sent_at' => $ago($when)]);
    $usedPairs = [];
    $pairConv = function ($c, $w, $t, $when) use ($conv, &$usedPairs) { $usedPairs["$c-$w"] = true; return $conv($c, $w, $t, $when); };

    $c1 = $pairConv($maria, $juan, $t1, '-4 hours');
    $msg($c1, $juan,  'Good morning! Kaya ko ma-ayos ang faucet ngayong araw.', '-4 hours');
    $msg($c1, $maria, 'Sige! Anong oras ka available?', '-235 minutes');
    $msg($c1, $juan,  'Around 2PM po. Sasabihin ko na lang kung malapit na ako.', '-230 minutes', 0);

    $c2 = $pairConv($maria, $carlo, $t3, '-5 hours');
    $msg($c2, $carlo, 'Andito na ako sa Robinsons. Send na po ng list.', '-90 minutes');
    $msg($c2, $maria, 'Rice 5kg, eggs 1 tray, cooking oil 1L, at 2 can sardinas. Salamat!', '-88 minutes');
    $msg($c2, $carlo, 'Nakita ko na. 30 mins lang babalik na ako.', '-85 minutes', 0);

    $c3 = $pairConv($tony, $pedro, $t5, '-2 days');
    $msg($c3, $tony,  'Pedro, pwede ka bukas ng umaga?', '-2 days');
    $msg($c3, $pedro, 'Opo, 8AM nandyan na ako.', '-2 days');

    // Extra chats on tasks that are still open for bids / already finished
    foreach ([[$lita, $rolly, $t9, 'Sir Rolly, pwede po ba bukas ng hapon?'], [$maria, $pedro, $t1, 'Pedro, salamat sa bid. Titingnan ko muna ang ibang offer.'],
              [$lita, $ana, $t11, 'Ana, maraming salamat sa linis! Babalikan ka namin.']] as [$c, $w, $t, $body]) {
        $cv = $pairConv($c, $w, $t, '-3 hours');
        $msg($cv, $c, $body, '-170 minutes');
    }

    // 37 completed jobs from the past weeks (history for reports, ratings and earnings).
    $jobs = [
        ['Home Maintenance & Repairs', 'Unclog bathroom sink', 250], ['Solar & Electrical Upgrade', 'Replace broken outlet and breaker', 300],
        ['Roofing & Waterproofing', 'Repair leaking roof near the kitchen', 1200], ['CCTV & Security Install', 'Install 4 CCTV cameras', 1800],
        ['Welding & Metalwork', 'Weld loose gate hinge', 500], ['Masonry & Tiling', 'Tile bathroom floor (3 sqm)', 1500],
        ['Glass & Window Repair', 'Replace cracked window glass', 450], ['Locksmith & Keys', 'Duplicate house keys and fix door lock', 150],
        ['Furniture Assembly', 'Assemble two-door wardrobe', 400], ['Sewing & Tailoring', 'Hem curtains and school uniforms', 350],
        ['Catering & Food Prep', 'Catering for 30 guests (birthday)', 2500], ['Baking & Pastry', 'Bake a birthday cake', 700],
        ['Water Delivery', 'Refill and deliver 5 water containers', 120], ['Gas Tank Delivery', 'Deliver an LPG tank', 100],
        ['Childcare & Babysitting', 'Babysit two kids (evening)', 400], ['Elder Care', 'Companion for my lola for a day', 600],
        ['Photography & Video', 'Photographer for a baptism', 1500], ['Tutoring & Review', 'Tutor Grade 6 math (4 sessions)', 600],
        ['Computer & Internet Setup', 'Set up home Wi-Fi router', 350], ['Pest Control', 'Pest control for the kitchen', 800],
        ['Pet Care', 'Groom two dogs', 400], ['Gardening & Landscaping', 'Landscape the front garden', 900],
        ['Moving & Hauling', 'Move sofa and cabinet to new house', 500], ['Vehicle Care & Washing', 'Wash and wax the family car', 350],
        ['Motorcycle Repair', 'Motorcycle tune-up and chain adjust', 450], ['Tarpaulin & Printing', 'Print tarpaulin for the fiesta', 600],
        ['Event Hosting & Emcee', 'Emcee for the barangay program', 1000], ['Sound System Setup', 'Sound system for a wake', 800],
        ['Livestock & Poultry Care', 'Clean and feed the chicken coop', 250], ['Farm Labor & Harvest', 'Half-day rice harvest help', 500],
        ['Fishing & Boat Help', 'Check boat engine', 700], ['Tricycle & Transport', 'Tricycle trip to the hospital', 200],
        ['Waste Hauling & Clean-up', 'Haul garden waste', 300], ['Painting & Murals', 'Paint mural on the front wall', 1200],
        ['Massage & Wellness', 'Home massage (hilot)', 400], ['Hair & Beauty Services', 'Family haircut at home', 300],
        ['Translation & Documentation', 'Fill in and translate documents', 500],
    ];
    $methods = ['cash', 'gcash', 'maya'];
    $reviewTexts = [5 => ['Napakabilis at maayos ang trabaho!', 'Very reliable, will hire again.', 'Sulit ang bayad, salamat po!'],
                    4 => ['Good work, on time.', 'Maayos naman, konting bagal lang.'], 3 => ['Okay lang, may kaunting pagkukulang.'], 2 => ['Late dumating.']];
    $ratings = [5, 5, 4, 5, 3, 5, 4, 5, 5, 4, 2, 5, 4, 5, 5, 3, 5, 4, 5, 5];
    $payments = [['task' => $t8, 'payer' => $maria, 'payee' => $carlo, 'amount' => 200, 'method' => 'cash', 'ref' => null, 'when' => '-11 days'],
                 ['task' => $t10, 'payer' => $maria, 'payee' => $juan, 'amount' => 500, 'method' => 'gcash', 'ref' => '1009 482 771', 'when' => '-23 days'],
                 ['task' => $t11, 'payer' => $lita, 'payee' => $ana, 'amount' => 450, 'method' => 'cash', 'ref' => null, 'when' => '-8 days']];
    $notes = [];
    $reviewsWanted = [];

    foreach ($jobs as $i => [$catName, $title, $budget]) {
        $cid = $cat[$catName];
        $pool = array_values(array_unique(array_filter($catWorkers[$cid] ?? [], fn($w) => in_array($w, $verified, true))));
        $worker = $pool ? $pool[$i % count($pool)] : $verified[($i * 5 + 3) % count($verified)];
        $client = $clients[($i * 7 + 2) % count($clients)];
        for ($tries = 0; isset($usedPairs["$client-$worker"]) && $tries < 40; $tries++) $client = $clients[($i * 7 + 2 + $tries + 1) % count($clients)];
        $price = $budget - ($i % 3 === 1 ? 50 : 0);
        $method = $methods[$i % 3];
        $daysAgo = 58 - (int)($i * 1.2);
        $created = "-{$daysAgo} days";
        $done = '-' . ($daysAgo - 1) . ' days';
        $bids = [$bid($worker, $price, 'Kaya ko po ito, may sariling gamit.', 'accepted', "-{$daysAgo} days +2 hours")];
        if ($i < 5) {
            $other = $verified[($i * 3 + 7) % count($verified)];
            if ($other === $worker) $other = $verified[($i * 3 + 8) % count($verified)];
            $bids[] = $bid($other, $budget, 'Pwede rin po ako.', 'rejected', "-{$daysAgo} days +3 hours");
        }
        $tid = $task(['client_id' => $client, 'category_id' => $cid, 'title' => $title, 'description' => $title . ' — Barangay Sicsican.',
            'budget' => $budget, 'urgency' => ['Flexible', 'This week', 'Tomorrow', 'Today', 'ASAP'][$i % 5],
            'location' => 'Purok ' . (($i % 5) + 1), 'payment_method' => $method, 'status' => 'completed',
            'assigned_worker_id' => $worker, 'agreed_price' => $price, 'created_at' => $ago($created), 'completed_at' => $ago($done)], $bids);

        $cv = $pairConv($client, $worker, $tid, "-{$daysAgo} days +4 hours");
        $msg($cv, $client, 'Salamat sa pag-accept ng bid. Kita tayo sa Purok ' . (($i % 5) + 1) . '.', "-{$daysAgo} days +5 hours");

        $payments[] = ['task' => $tid, 'payer' => $client, 'payee' => $worker, 'amount' => $price, 'method' => $method,
            'ref' => $method === 'cash' ? null : strtoupper(substr($method, 0, 2)) . '-' . sprintf('%010d', 4100000000 + $i * 7919), 'when' => $done];
        $notes[] = [$worker, $tid, 'completed', '"' . $title . '" was marked complete — ₱' . number_format($price) . ' paid via ' . strtoupper($method), $done];
        if ($i < 20) $reviewsWanted[] = [$tid, $client, $worker, $ratings[$i], $done, $i];
    }

    // Payments for completed tasks
    foreach ($payments as $p) {
        $ins('payments', ['task_id' => $p['task'], 'payer_id' => $p['payer'], 'payee_id' => $p['payee'], 'amount' => $p['amount'],
            'method' => $p['method'], 'reference_no' => $p['ref'], 'status' => 'paid', 'paid_at' => $ago($p['when'])]);
    }

    // Reviews (both directions)
    $rev = fn($t, $from, $to, $r, $c, $when) => $ins('reviews', ['task_id' => $t, 'reviewer_id' => $from, 'reviewee_id' => $to, 'rating' => $r, 'comment' => $c, 'created_at' => $ago($when)]);
    $rev($t8, $maria, $carlo, 5, 'Very fast and reliable! Highly recommended.', '-11 days');
    $rev($t8, $carlo, $maria, 5, 'Clear instructions and paid right away. Salamat po!', '-11 days');
    $rev($t10, $maria, $juan, 4, 'Good work, aircon is cold again.', '-23 days');
    $rev($t10, $juan, $maria, 5, 'Mabait na client, maayos kausap.', '-23 days');
    $rev($t11, $lita, $ana, 5, 'Spotless! Will hire again.', '-8 days');
    foreach ($reviewsWanted as [$tid, $client, $worker, $stars, $when, $i]) {
        $rev($tid, $client, $worker, $stars, $reviewTexts[$stars][$i % count($reviewTexts[$stars])], $when);
        $rev($tid, $worker, $client, 5 - ($i % 7 === 0 ? 1 : 0), 'Maayos kausap at nagbayad agad.', $when);
    }

    // Notifications
    $note = fn($u, $t, $type, $m, $when, $read = 0) => $ins('notifications', ['user_id' => $u, 'task_id' => $t, 'type' => $type, 'message' => $m, 'is_read' => $read, 'created_at' => $ago($when)]);
    $note($maria, $t1, 'bid', 'Juan Dela Cruz bid ₱300 on "Fix leaking kitchen faucet"', '-4 hours');
    $note($maria, $t1, 'bid', 'Pedro Santos bid ₱320 on "Fix leaking kitchen faucet"', '-3 hours');
    $note($carlo, $t3, 'bid_accepted', 'Your ₱150 bid on "Grocery run — Robinsons Place Palawan" was accepted', '-5 hours', 1);
    $note($lita, $t9, 'bid', 'Rolly Manalo bid ₱400 on "Install ceiling fan in bedroom"', '-18 hours');
    $note($admin, null, 'verification', 'Bong Torres submitted a Barangay Clearance for verification', '-1 day');
    foreach ($notes as [$u, $t, $type, $m, $when]) $note($u, $t, $type, $m, $when, 1);
}
