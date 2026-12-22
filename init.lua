local modname = core.get_current_modname()
local storage = core.get_mod_storage()

local YAW_OFFSET = math.pi
local MAX_RADIUS = 7.0
local MAX_OWLS_NEARBY = 15
local SPAWN_INTERVAL = 3.0

local ANIM_FLY = {x = 0.0, y = 3.5}

local function is_apple_item(item_name)
    if not item_name or item_name == "" then
        return false
    end
    return item_name == "default:apple"
        or item_name == "mcl_core:apple"
        or item_name:find("apple") ~= nil
end

local function spawn_tame_particles(pos, success)
    local tex = success and "default_item_smoke.png^[colorize:#55ff55:180"
        or "default_item_smoke.png^[colorize:#ffaa00:160"

    core.add_particlespawner({
        amount = success and 18 or 8,
        time = 0.2,
        minpos = vector.subtract(pos, 0.3),
        maxpos = vector.add(pos, 0.3),
        minvel = {x = -1, y = 1, z = -1},
        maxvel = {x = 1, y = 2.5, z = 1},
        minacc = {x = 0, y = -2, z = 0},
        maxacc = {x = 0, y = -2, z = 0},
        minexptime = 0.5,
        maxexptime = 1.0,
        minsize = 2,
        maxsize = 4,
        texture = tex,
    })
end

local function pick_valid_item(candidates)
    local valid = {}
    for _, item_str in ipairs(candidates) do
        local item_name = item_str:match("^([^%s]+)")
        if item_name and core.registered_items[item_name] then
            table.insert(valid, item_str)
        end
    end
    if #valid > 0 then
        return valid[math.random(#valid)]
    end
    return nil
end

local function generate_owl_loot(inv)
    local common_pool = {
        "default:paper 2", "mcl_core:paper 2",
        "default:book 1", "mcl_books:book 1",
        "default:apple 2", "mcl_core:apple 2",
        "farming:bread 1", "mcl_farming:bread 1",
        "default:stick 3", "mcl_core:stick 3",
    }
    local rare_pool = {
        "default:coal_lump 3", "mcl_core:coal_lump 3",
        "default:iron_ingot 2", "mcl_core:iron_ingot 2",
        "default:torch 4", "mcl_torches:torch 4",
        "default:gold_nugget 3", "mcl_core:gold_nugget 3",
    }
    local legendary_pool = {
        "default:gold_ingot 1", "mcl_core:gold_ingot 1",
        "default:diamond 1", "mcl_core:diamond 1",
        "default:mese_crystal 1", "mcl_core:emerald 1",
    }

    for slot = 1, 4 do
        local roll = math.random(1, 100)
        local chosen_item = nil

        if 45 >= roll then
            chosen_item = nil
        elseif 75 >= roll then
            chosen_item = pick_valid_item(common_pool)
        elseif 93 >= roll then
            chosen_item = pick_valid_item(rare_pool)
        else
            chosen_item = pick_valid_item(legendary_pool)
        end

        if chosen_item then
            inv:set_stack("main", slot, ItemStack(chosen_item))
        end
    end
end

local active_owls = {}

local function get_or_create_owl_inventory(self, saved_stacks, saved_parcel)
    if self.inv_name and core.get_inventory({type = "detached", name = self.inv_name}) then
        return core.get_inventory({type = "detached", name = self.inv_name})
    end

    self.owl_id = self.owl_id or (tostring(os.time()) .. "_" .. tostring(math.random(100000, 999999)))
    self.inv_name = modname .. "_pouch_" .. self.owl_id

    local inv = core.create_detached_inventory(self.inv_name, {
        on_put = function(inv_ref, listname, index, stack, player)
            self.interacted = true
        end,
        on_take = function(inv_ref, listname, index, stack, player)
            self.interacted = true
        end,
    })
    inv:set_size("main", 4)
    inv:set_size("parcel", 1)

    if saved_stacks then
        for i = 1, 4 do
            if saved_stacks[i] and saved_stacks[i] ~= "" then
                inv:set_stack("main", i, ItemStack(saved_stacks[i]))
            end
        end
    else
        generate_owl_loot(inv)
    end

    if saved_parcel and saved_parcel ~= "" then
        inv:set_stack("parcel", 1, ItemStack(saved_parcel))
    end

    return inv
end

local function show_owl_pouch_formspec(self, player)
    local inv = get_or_create_owl_inventory(self)
    local pname = player:get_player_name()
    active_owls[self.owl_id] = self

    local formspec
    if self.owner then
        local bg_color = string.char(35) .. "222222"
        formspec =
            "size[8,8.3]" ..
            "label[2.1,0.1;Сумка ручной совы (" .. core.formspec_escape(self.owner) .. ")]" ..
            "list[detached:" .. self.inv_name .. ";main;2,0.7;4,1;]" ..
            "box[0.3,1.9;7.2,1.8;" .. bg_color .. "]" ..
            "label[0.5,2.0;Отправить посылку:]" ..
            "list[detached:" .. self.inv_name .. ";parcel;0.6,2.5;1,1;]" ..
            "field[2.2,2.8;2.3,0.8;target_box;Номер ящика (1-999);]" ..
            "button[4.6,2.5;2.5,0.8;send_parcel;Отправить]" ..
            "list[current_player;main;0,4.1;8,1;]" ..
            "list[current_player;main;0,5.3;8,3;8]" ..
            "listring[detached:" .. self.inv_name .. ";main]" ..
            "listring[current_player;main]" ..
            "listring[detached:" .. self.inv_name .. ";parcel]" ..
            "listring[current_player;main]"
    else
        formspec =
            "size[8,6.5]" ..
            "label[2.3,0.1;Сумка дикой совы-почтальона]" ..
            "list[detached:" .. self.inv_name .. ";main;2,0.8;4,1;]" ..
            "list[current_player;main;0,2.3;8,1;]" ..
            "list[current_player;main;0,3.5;8,3;8]" ..
            "listring[detached:" .. self.inv_name .. ";main]" ..
            "listring[current_player;main]"
    end

    core.show_formspec(pname, modname .. ":owl_ui_" .. self.owl_id, formspec)
end

local function get_nearest_player(pos)
    local nearest_player = nil
    local min_dist = 1000
    for _, player in ipairs(core.get_connected_players()) do
        local p_pos = player:get_pos()
        if p_pos then
            local dist = vector.distance(pos, p_pos)
            if min_dist > dist then
                min_dist = dist
                nearest_player = player
            end
        end
    end
    return nearest_player, min_dist
end

local function play_owl_hoot(self)
    local pos = self.object:get_pos()
    if not pos then return end

    core.sound_play("owl_hoot", {
        pos = pos,
        gain = 0.6,
        max_hear_distance = 20,
        pitch = 0.9 + math.random() * 0.25,
    }, true)
end

local function choose_new_flight_direction(self)
    local pos = self.object:get_pos()
    if not pos then return end

    if self.delivery_pos then
        local target = {x = self.delivery_pos.x, y = self.delivery_pos.y + 1.0, z = self.delivery_pos.z}
        local dir = vector.direction(pos, target)
        local speed = 5.5
        local vel = vector.multiply(dir, speed)
        self.object:set_velocity(vel)
        self.object:set_yaw(core.dir_to_yaw(vel) + YAW_OFFSET)
        self.timer = 1.0
        return
    end

    local speed = 3.0
    local yaw
    local vy = (math.random() - 0.5) * 1.5

    local target_player = nil
    local dist = 1000
    local allowed_radius = MAX_RADIUS

    if self.owner then
        target_player = core.get_player_by_name(self.owner)
        if target_player then
            local p_pos = target_player:get_pos()
            if p_pos then
                dist = vector.distance(pos, p_pos)
                allowed_radius = 5.0
            end
        end
    else
        target_player, dist = get_nearest_player(pos)
    end

    if target_player then
        local p_pos = target_player:get_pos()
        local target_pos = {x = p_pos.x, y = p_pos.y + 2.5, z = p_pos.z}

        if dist > allowed_radius then
            local dir = vector.direction(pos, target_pos)
            yaw = core.dir_to_yaw(dir)
            vy = dir.y * speed
        else
            local to_player = vector.direction(pos, target_pos)
            local base_yaw = core.dir_to_yaw(to_player)
            yaw = base_yaw + (math.random() - 0.5) * 2.0

            if pos.y > p_pos.y + 4.5 then
                vy = -1.2
            elseif p_pos.y + 1.5 > pos.y then
                vy = 1.2
            end
        end
    else
        yaw = math.random() * math.pi * 2
    end

    local node_below = core.get_node_or_nil({x = pos.x, y = pos.y - 1.5, z = pos.z})
    if node_below and node_below.name ~= "air" then
        vy = 1.5
    end

    local vx = -math.sin(yaw) * speed
    local vz = math.cos(yaw) * speed
    local vel = {x = vx, y = vy, z = vz}

    self.object:set_velocity(vel)
    self.object:set_yaw(core.dir_to_yaw(vel) + YAW_OFFSET)
    self.timer = math.random(1, 3)
end

core.register_entity(modname .. ":owl", {
    initial_properties = {
        visual = "mesh",
        mesh = "Owl_postman.gltf",
        textures = {
            "legs.png",
            "ears.png",
            "face.png",
            "pouch.png",
            "owl.png",
            "wing.png",
            "tail.png",
        },
        visual_size = {x = 10, y = 10, z = 10},
        collisionbox = {-0.3, 0.0, -0.3, 0.3, 0.7, 0.3},
        physical = true,
        collide_with_objects = false,
        makes_footstep_sound = false,
    },

    timer = 0,
    sound_timer = 0,
    owl_id = nil,
    inv_name = nil,
    interacted = false,
    owner = nil,
    delivery_pos = nil,
    delivery_box_num = nil,
    delivery_stuck_ticks = 0,

    on_activate = function(self, staticdata, dtime_s)
        self.object:set_armor_groups({immortal = 1})
        self.object:set_acceleration({x = 0, y = 0, z = 0})
        self.object:set_animation(ANIM_FLY, 1.0, 0, true)
        self.sound_timer = math.random(3, 10)

        local saved_stacks = nil
        local saved_parcel = nil
        if staticdata and staticdata ~= "" then
            local data = core.deserialize(staticdata)
            if type(data) == "table" then
                self.owl_id = data.owl_id
                self.interacted = data.interacted or false
                self.owner = data.owner
                self.delivery_pos = data.delivery_pos
                self.delivery_box_num = data.delivery_box_num
                saved_stacks = data.stacks
                saved_parcel = data.parcel
            end
        end

        if self.owner then
            self.object:set_nametag_attributes({
                text = "Сова (" .. self.owner .. ")",
                color = "#88ff88",
            })
        end

        get_or_create_owl_inventory(self, saved_stacks, saved_parcel)
        active_owls[self.owl_id] = self
        choose_new_flight_direction(self)
    end,

    get_staticdata = function(self)
        local inv = get_or_create_owl_inventory(self)
        local stacks = {}
        for i = 1, 4 do
            stacks[i] = inv:get_stack("main", i):to_string()
        end
        return core.serialize({
            owl_id = self.owl_id,
            interacted = self.interacted,
            owner = self.owner,
            delivery_pos = self.delivery_pos,
            delivery_box_num = self.delivery_box_num,
            stacks = stacks,
            parcel = inv:get_stack("parcel", 1):to_string(),
        })
    end,

    on_rightclick = function(self, clicker)
        if not clicker or not clicker:is_player() then
            return
        end

        local pname = clicker:get_player_name()
        local wielded = clicker:get_wielded_item()
        local item_name = wielded:get_name()
        local pos = self.object:get_pos()

        if is_apple_item(item_name) then
            if not self.owner then
                if not core.is_creative_enabled(pname) then
                    wielded:take_item(1)
                    clicker:set_wielded_item(wielded)
                end

                play_owl_hoot(self)
                if math.random(1, 100) >= 51 then
                    self.owner = pname
                    self.interacted = true
                    self.object:set_nametag_attributes({
                        text = "Сова (" .. pname .. ")",
                        color = "#88ff88",
                    })
                    spawn_tame_particles(pos, true)
                    core.chat_send_player(pname, "Вы приручили сову-почтальона!")
                else
                    spawn_tame_particles(pos, false)
                    core.chat_send_player(pname, "Сова съела яблоко, но пока присматривается к вам...")
                end
                return
            elseif self.owner == pname then
                if not core.is_creative_enabled(pname) then
                    wielded:take_item(1)
                    clicker:set_wielded_item(wielded)
                end
                play_owl_hoot(self)
                spawn_tame_particles(pos, true)
                core.chat_send_player(pname, "Ваша сова радостно ухнула!")
                return
            end
        end

        if self.owner and self.owner ~= pname then
            core.chat_send_player(pname, "Эта сова-почтальон принадлежит игроку " .. self.owner .. "!")
            return
        end

        self.interacted = true
        play_owl_hoot(self)
        show_owl_pouch_formspec(self, clicker)
    end,

    on_step = function(self, dtime)
        self.timer = self.timer - dtime
        self.sound_timer = self.sound_timer - dtime

        local vel = self.object:get_velocity()
        local pos = self.object:get_pos()

        if 0 >= self.sound_timer then
            play_owl_hoot(self)
            self.sound_timer = math.random(6, 15)
        end

        if self.delivery_pos and pos then
            local target = {x = self.delivery_pos.x, y = self.delivery_pos.y + 1.0, z = self.delivery_pos.z}
            local dist_to_box = vector.distance(pos, target)

            if vel and 1.0 > vector.length(vel) then
                self.delivery_stuck_ticks = self.delivery_stuck_ticks + 1
                if self.delivery_stuck_ticks > 30 then
                    self.object:set_pos(target)
                    dist_to_box = 0
                end
            else
                self.delivery_stuck_ticks = 0
            end

            if 1.8 >= dist_to_box then
                local box_pos = self.delivery_pos
                local box_num = self.delivery_box_num or "?"
                local inv = get_or_create_owl_inventory(self)
                local parcel_stack = inv:get_stack("parcel", 1)

                local node = core.get_node_or_nil(box_pos)
                if node and node.name == modname .. ":mailbox" then
                    local box_meta = core.get_meta(box_pos)
                    local box_inv = box_meta:get_inventory()

                    if not parcel_stack:is_empty() then
                        if box_inv:room_for_item("main", parcel_stack) then
                            box_inv:add_item("main", parcel_stack)
                            inv:set_stack("parcel", 1, ItemStack(""))
                            play_owl_hoot(self)
                            spawn_tame_particles(pos, true)
                            if self.owner then
                                core.chat_send_player(self.owner, "Сова доставила посылку в почтовый ящик №" .. box_num .. "!")
                            end
                        else
                            spawn_tame_particles(pos, false)
                            if self.owner then
                                core.chat_send_player(self.owner, "Почтовый ящик №" .. box_num .. " переполнен! Сова вернула посылку.")
                            end
                        end
                    end
                else
                    if self.owner then
                        core.chat_send_player(self.owner, "Почтовый ящик №" .. box_num .. " не найден! Сова вернула посылку.")
                    end
                end

                self.delivery_pos = nil
                self.delivery_box_num = nil
                self.delivery_stuck_ticks = 0
                choose_new_flight_direction(self)
                return
            end

            if 0 >= self.timer then
                choose_new_flight_direction(self)
            end
            return
        end

        local too_far = false
        if pos then
            if self.owner then
                local owner_obj = core.get_player_by_name(self.owner)
                if owner_obj then
                    local o_pos = owner_obj:get_pos()
                    if o_pos then
                        local dist = vector.distance(pos, o_pos)
                        if dist > 18.0 then
                            self.object:set_pos({x = o_pos.x, y = o_pos.y + 2.5, z = o_pos.z})
                            choose_new_flight_direction(self)
                            return
                        elseif dist > 5.0 then
                            too_far = true
                        end
                    end
                end
            else
                local _, dist = get_nearest_player(pos)
                if dist > 25.0 and not self.interacted then
                    if self.inv_name then
                        core.remove_detached_inventory(self.inv_name)
                    end
                    self.object:remove()
                    return
                end
                if dist > MAX_RADIUS then
                    too_far = true
                end
            end
        end

        local stuck = (vel ~= nil and 0.5 > vector.length(vel))

        if 0 >= self.timer or too_far or stuck then
            choose_new_flight_direction(self)
        elseif vel and (vel.x ~= 0 or vel.z ~= 0) then
            self.object:set_yaw(core.dir_to_yaw(vel) + YAW_OFFSET)
        end
    end,

    on_punch = function(self, puncher)
        if not puncher or not puncher:is_player() then
            return
        end

        local pname = puncher:get_player_name()
        if self.owner then
            if self.owner ~= pname then
                core.chat_send_player(pname, "Нельзя трогать чужую прирученную сову!")
                return
            end
            if not puncher:get_player_control().sneak then
                core.chat_send_player(pname, "Зажмите Shift + ЛКМ, чтобы отпустить вашу сову.")
                return
            end
        end

        if self.owl_id then
            active_owls[self.owl_id] = nil
        end
        if self.inv_name then
            core.remove_detached_inventory(self.inv_name)
        end
        self.object:remove()
    end,
})

core.register_on_player_receive_fields(function(player, formname, fields)
    local owl_prefix = modname .. ":owl_ui_"
    if formname:sub(1, #owl_prefix) ~= owl_prefix then
        return false
    end

    if fields.send_parcel or fields.key_enter_field == "target_box" then
        local owl_id = formname:sub(#owl_prefix + 1)
        local self = active_owls[owl_id]
        local pname = player:get_player_name()

        if not self or not self.object or not self.object:get_pos() then
            core.chat_send_player(pname, "Сова улетела слишком далеко!")
            return true
        end

        if self.owner ~= pname then
            return true
        end

        local inv = get_or_create_owl_inventory(self)
        local parcel_stack = inv:get_stack("parcel", 1)
        if parcel_stack:is_empty() then
            core.chat_send_player(pname, "Сначала положите предмет в слот «Отправить посылку»!")
            return true
        end

        local num = tonumber(fields.target_box)
        if not num or math.floor(num) ~= num or 1 > num or num > 999 then
            core.chat_send_player(pname, "Ошибка: введите номер ящика от 1 до 999!")
            return true
        end

        local num_str = tostring(num)
        local box_pos_str = storage:get_string("mailbox_pos_" .. num_str)
        if box_pos_str == "" then
            core.chat_send_player(pname, "Почтовый ящик №" .. num_str .. " не найден в мире!")
            return true
        end

        local box_pos = core.string_to_pos(box_pos_str)
        if not box_pos then
            core.chat_send_player(pname, "Ошибка координат ящика №" .. num_str .. "!")
            return true
        end

        self.delivery_pos = box_pos
        self.delivery_box_num = num_str
        self.delivery_stuck_ticks = 0
        play_owl_hoot(self)
        choose_new_flight_direction(self)

        core.close_formspec(pname, formname)
        core.chat_send_player(pname, "Сова вылетела с посылкой к ящику №" .. num_str .. "!")
        return true
    end

    return false
end)

local spawn_timer = 0
core.register_globalstep(function(dtime)
    spawn_timer = spawn_timer + dtime
    if SPAWN_INTERVAL > spawn_timer then
        return
    end
    spawn_timer = 0

    for _, player in ipairs(core.get_connected_players()) do
        local p_pos = player:get_pos()
        if p_pos then
            local nearby_objs = core.get_objects_inside_radius(p_pos, 15.0)
            local owl_count = 0
            for _, obj in ipairs(nearby_objs) do
                local ent = obj:get_luaentity()
                if ent and ent.name == modname .. ":owl" and not ent.owner then
                    owl_count = owl_count + 1
                end
            end

            if MAX_OWLS_NEARBY > owl_count then
                local angle = math.random() * math.pi * 2
                local dist = 4.0 + math.random() * 3.0
                local spawn_pos = {
                    x = p_pos.x + math.cos(angle) * dist,
                    y = p_pos.y + 2.0 + math.random() * 2.0,
                    z = p_pos.z + math.sin(angle) * dist,
                }

                local node = core.get_node_or_nil(spawn_pos)
                if node and node.name == "air" then
                    core.add_entity(spawn_pos, modname .. ":owl")
                end
            end
        end
    end
end)

core.register_craftitem(modname .. ":owl_spawner", {
    description = "Сова-почтальон (летающая)",
    inventory_image = "owl_item.png",

    on_place = function(itemstack, placer, pointed_thing)
        if pointed_thing.type ~= "node" then
            return itemstack
        end

        local pos = pointed_thing.above
        pos.y = pos.y + 0.5
        core.add_entity(pos, modname .. ":owl")

        if not core.is_creative_enabled(placer:get_player_name()) then
            itemstack:take_item()
        end
        return itemstack
    end,
})

local function get_mailbox_formspec(pos)
    local meta = core.get_meta(pos)
    local box_num = meta:get_string("box_number")
    local pos_coord = pos.x .. "," .. pos.y .. "," .. pos.z
    local sz = "size[" .. "8,6.5" .. "]"

    if box_num == "" then
        return sz ..
            "label[2.1,0.2;Настройка почтового ящика]" ..
            "field[2.5,1.2;2.2,0.8;box_num;Введите номер (1-999);]" ..
            "button[4.8,0.9;1.8,0.8;save_num;Сохранить]" ..
            "list[current_player;main;0,2.3;8,1;]" ..
            "list[current_player;main;0,3.5;8,3;8]"
    else
        return sz ..
            "label[2.4,0.1;Почтовый ящик №" .. core.formspec_escape(box_num) .. "]" ..
            "list[nodemeta:" .. pos_coord .. ";main;3,0.8;2,1;]" ..
            "list[current_player;main;0,2.3;8,1;]" ..
            "list[current_player;main;0,3.5;8,3;8]" ..
            "listring[nodemeta:" .. pos_coord .. ";main]" ..
            "listring[current_player;main]"
    end
end

core.register_node(modname .. ":mailbox", {
    description = "Почтовый ящик",
    drawtype = "mesh",
    mesh = "Mailbox.gltf",
    tiles = {
        "mailbox.png",
    },
    paramtype = "light",
    paramtype2 = "facedir",
    visual_scale = 10.0,

    selection_box = {
        type = "fixed",
        fixed = {-0.3, -0.5, -0.3, 0.3, 0.7, 0.3},
    },
    collision_box = {
        type = "fixed",
        fixed = {-0.3, -0.5, -0.3, 0.3, 0.7, 0.3},
    },

    groups = {choppy = 2, oddly_breakable_by_hand = 2},
    is_ground_content = false,

    on_construct = function(pos)
        local meta = core.get_meta(pos)
        meta:set_string("infotext", "Почтовый ящик (не настроен)")
        meta:set_string("box_number", "")
        local inv = meta:get_inventory()
        inv:set_size("main", 2)
    end,

    on_rightclick = function(pos, node, clicker, itemstack, pointed_thing)
        if not clicker or not clicker:is_player() then
            return itemstack
        end
        local pname = clicker:get_player_name()
        local pos_str = core.pos_to_string(pos)
        core.show_formspec(pname, modname .. ":mailbox_" .. pos_str, get_mailbox_formspec(pos))
        return itemstack
    end,

    can_dig = function(pos, player)
        local meta = core.get_meta(pos)
        local inv = meta:get_inventory()
        return inv:is_empty("main")
    end,

    on_destruct = function(pos)
        local meta = core.get_meta(pos)
        local box_num = meta:get_string("box_number")
        if box_num ~= "" then
            storage:set_string("mailbox_pos_" .. box_num, "")
        end
    end,

    after_dig_node = function(pos, oldnode, oldmetadata, digger)
        if oldmetadata and oldmetadata.fields and oldmetadata.fields.box_number then
            local box_num = oldmetadata.fields.box_number
            if box_num ~= "" then
                storage:set_string("mailbox_pos_" .. box_num, "")
            end
        end
    end,
})

core.register_on_player_receive_fields(function(player, formname, fields)
    local prefix = modname .. ":mailbox_"
    if formname:sub(1, #prefix) ~= prefix then
        return false
    end

    if fields.save_num or fields.key_enter_field == "box_num" then
        local pos_str = formname:sub(#prefix + 1)
        local pos = core.string_to_pos(pos_str)
        if not pos then
            return true
        end

        local pname = player:get_player_name()
        local num = tonumber(fields.box_num)

        if not num or math.floor(num) ~= num or 1 > num or num > 999 then
            core.chat_send_player(pname, "Ошибка: введите целое число от 1 до 999!")
            return true
        end

        local num_str = tostring(num)
        local existing_pos_str = storage:get_string("mailbox_pos_" .. num_str)

        if existing_pos_str ~= "" and existing_pos_str ~= pos_str then
            core.chat_send_player(pname, "Номер №" .. num_str .. " уже занят другим почтовым ящиком!")
            return true
        end

        local meta = core.get_meta(pos)
        meta:set_string("box_number", num_str)
        meta:set_string("infotext", "Почтовый ящик №" .. num_str)
        storage:set_string("mailbox_pos_" .. num_str, pos_str)

        core.chat_send_player(pname, "Почтовому ящику присвоен номер №" .. num_str .. "!")
        core.show_formspec(pname, formname, get_mailbox_formspec(pos))
        return true
    end

    return false
end)
