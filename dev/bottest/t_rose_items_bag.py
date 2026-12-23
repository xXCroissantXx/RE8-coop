"""t_rose_items_bag.py (dev only): what is in a bot's bag now: { item id: how many }"""
from hwlib import lua

BAG = """local im = sdk.get_managed_singleton('app.InventoryManager') local inv = im:call('get_activeInventory') local l = inv:call('get_items') local o = {}
for i = 0, l:call('get_Count') - 1 do local w = l:call('get_Item', i):call('get_work') o[#o+1] = w:get_field('ItemID') .. 'x' .. w:get_field('StackSize') end return table.concat(o, ' ')"""


def bag(c):
    return dict((w.split("x")[0], int(w.split("x")[1])) for w in lua(c, BAG).split() if "x" in w and w[0].isdigit())
