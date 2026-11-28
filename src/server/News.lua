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
		sender = opts.sender,
		mustRespond = opts.mustRespond or nil,
		attach = opts.attach,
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

-- первое письмо, требующее ответа
function News.pending(save)
	for _, it in ipairs(save.inbox) do
		if it.mustRespond and not it.done then
			return it
		end
	end
	return nil
end

-- журнал трансферов мира и движений состава команды
function News.logMove(save, team, text)
	save.worldMoves = save.worldMoves or {}
	table.insert(save.worldMoves, 1, { day = save.day, text = text, teamId = team and team.id or nil })
	while #save.worldMoves > 40 do
		table.remove(save.worldMoves)
	end
	if team then
		team.moves = team.moves or {}
		table.insert(team.moves, 1, { day = save.day, text = text })
		while #team.moves > 10 do
			table.remove(team.moves)
		end
	end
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
