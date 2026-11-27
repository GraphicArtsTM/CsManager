-- News: входящие сообщения менеджера
local News = {}

local MAX = 80

-- opts: { kind = "info"/"match"/"invite"/"finance"/"transfer"/"board", action = {...}, important = bool }
function News.add(save, title, body, opts)
	opts = opts or {}
	save.newsSeq = (save.newsSeq or 0) + 1
	local item = {
		id = save.newsSeq,
		day = save.day,
		title = title,
		body = body or "",
		kind = opts.kind or "info",
		action = opts.action,
		read = false,
		important = opts.important or false,
	}
	table.insert(save.inbox, 1, item)
	while #save.inbox > MAX do
		table.remove(save.inbox)
	end
	if opts.important then
		save.stopFlag = true
	end
	return item
end

function News.unread(save)
	local n = 0
	for _, it in ipairs(save.inbox) do
		if not it.read then
			n = n + 1
		end
	end
	return n
end

return News
