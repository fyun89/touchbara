/// The keys this version does not use. A key in the top level, `bar`, `appearance`, `classic` or `glass` is
/// kept as it was read and named in its own warning. A key inside a group, an item, an action or a step is
/// not kept, because groups, items and steps are written from fixed keys, so one warning names them all and
/// says that the next save drops them.
extension LenientReader {
    /// The keys of one section that `known` does not name. Each is kept with its value and named in its own
    /// warning, and the name is cut the way every echoed text is cut. `field` is the section's name,
    /// or nil for the top level.
    mutating func keptKeys(
        _ members: [String: JSONValue], known: Set<String>, field: String?
    ) -> [String: JSONValue] {
        var kept: [String: JSONValue] = [:]
        for (key, value) in members where !known.contains(key) {
            let shown = ConfigDocument.echoed(key)
            let name = field.map { "\($0).\(shown)" } ?? shown
            kept[key] = value
            warn(name, "\(name) is not a setting this version knows. It is kept as it is and not used.")
        }
        return kept
    }

    /// Names, in one warning, the groups, items and actions that hold a key this version does not use. Those
    /// keys are not kept.
    mutating func noteUnknownGroupKeys(groups: JSONValue?, unused: JSONValue?) {
        guard GroupKeys.hasUnknownKey(inGroups: groups) || GroupKeys.hasUnknownKey(inItems: unused) else {
            return
        }
        let message =
            "groups and items have keys this version does not know. "
            + "They are not kept, so the next save drops them."
        warn("groups", message)
    }
}

/// The keys that a group, an item, an item's action, each step of its steps action and an item's image object
/// use. The reader names any other key, and does not keep it.
enum GroupKeys {
    private static let group: Set<String> = ["id", "name", "symbol", "items", "app"]
    private static let common: Set<String> = [
        "type", "id", "title", "symbol", "symbolColor", "image", "width"
    ]
    /// The keys of an item's `image` object, the file form of a picture: `{"file": name}`.
    private static let imageKeys: Set<String> = ["file"]

    /// True when a group in the `groups` list, or one of its items or actions, holds a key outside these
    /// sets.
    static func hasUnknownKey(inGroups value: JSONValue?) -> Bool {
        guard case .array(let groups)? = value else { return false }
        return groups.contains(where: groupHasUnknownKey)
    }

    /// True when an item in the `unused` list, or its action, the steps of that action or its image object, holds a
    /// key outside these sets.
    static func hasUnknownKey(inItems value: JSONValue?) -> Bool {
        guard case .array(let items)? = value else { return false }
        return items.contains(where: itemHasUnknownKey)
    }

    private static func groupHasUnknownKey(_ value: JSONValue) -> Bool {
        let members = JSONValue.members(of: value)
        guard Set(members.keys).isSubset(of: group) else { return true }
        return hasUnknownKey(inItems: members["items"])
    }

    private static func itemHasUnknownKey(_ value: JSONValue) -> Bool {
        let members = JSONValue.members(of: value)
        guard Set(members.keys).isSubset(of: itemKeys(typeName(members))) else { return true }
        if imageHasUnknownKey(members["image"]) { return true }
        guard let action = members["action"] else { return false }
        let actionMembers = JSONValue.members(of: action)
        let actionType = typeName(actionMembers)
        guard Set(actionMembers.keys).isSubset(of: actionKeys(actionType)) else { return true }
        return actionType == "steps" && stepsHaveUnknownKey(actionMembers["steps"])
    }

    /// True when the `image` of an item is an object that holds a key other than `file`. An image named by text, such
    /// as `appIcon`, has no keys, so it is never reported here.
    private static func imageHasUnknownKey(_ value: JSONValue?) -> Bool {
        !Set(JSONValue.members(of: value).keys).isSubset(of: imageKeys)
    }

    /// The keys of an item of `type`: the common keys, `action` and `worksIn` for a button, and `setting` for the kinds
    /// that take one.
    private static func itemKeys(_ type: String) -> Set<String> {
        switch type {
        case "button":
            return common.union(["action", "worksIn"])
        case "toggle", "slider":
            return common.union(["setting"])
        default:
            return common
        }
    }

    /// The keys of a button action of `type`.
    private static func actionKeys(_ type: String) -> Set<String> {
        switch type {
        case "keystroke":
            return ["type", "keyCode", "modifiers"]
        case "mediaKey":
            return ["type", "key"]
        case "openURL":
            return ["type", "url"]
        case "switchGroup":
            return ["type", "group"]
        case "typeText":
            return ["type", "text", "pressReturn"]
        case "runScript":
            return ["type", "path"]
        case "appCommand":
            return ["type", "button"]
        case "steps":
            return ["type", "steps"]
        default:
            return ["type"]
        }
    }

    /// True when the `steps` of a Run Steps action hold a step object with a key outside the keys of its own kind.
    private static func stepsHaveUnknownKey(_ value: JSONValue?) -> Bool {
        guard case .array(let steps)? = value else { return false }
        return steps.contains(where: stepHasUnknownKey)
    }

    /// True when a step object holds a key outside the keys of its own kind.
    private static func stepHasUnknownKey(_ value: JSONValue) -> Bool {
        let members = JSONValue.members(of: value)
        return !Set(members.keys).isSubset(of: stepKeys(typeName(members)))
    }

    /// The keys of a step of `type`, as the step's file form writes them: a keystroke has its key code and
    /// modifiers, a typed text its text, an address its url, and a wait its milliseconds under `ms`. Any other
    /// type has `type` only.
    private static func stepKeys(_ type: String) -> Set<String> {
        switch type {
        case "keystroke":
            return ["type", "keyCode", "modifiers"]
        case "typeText":
            return ["type", "text"]
        case "openURL":
            return ["type", "url"]
        case "wait":
            return ["type", "ms"]
        default:
            return ["type"]
        }
    }

    /// The `type` text of an object. The structure is checked before this runs, so the type is always text
    /// there.
    private static func typeName(_ members: [String: JSONValue]) -> String {
        guard case .string(let name)? = members["type"] else { return "" }
        return name
    }
}
