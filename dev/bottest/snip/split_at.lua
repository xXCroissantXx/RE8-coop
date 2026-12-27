-- split_at.lua (dev only): the chapter each way we have, and how the link stands
return table.concat({ tostring(coop8_current_chapter()), tostring(coop8_rose_story and coop8_rose_story()), coop8_join_role(), tostring(coop8_friend_pos(os.clock()) ~= nil), tostring(coop8_cutscene_running(os.clock())), tostring(coop8_settled(os.clock())) }, " ")
