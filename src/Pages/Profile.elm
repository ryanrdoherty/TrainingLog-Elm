module Pages.Profile exposing (Model, Msg(..), init, update, view)

import Html exposing (Html, button, div, h2, h3, input, label, p, text)
import Html.Attributes exposing (class, disabled, placeholder, type_, value)
import Html.Events exposing (onClick, onInput)
import Time
import Types.User exposing (Profile, User)


type alias Model =
    { displayName : String
    , preferredUnits : String
    , phoneNumber : String
    , firstDayOfWeek : String
    , editing : Bool
    , loading : Bool
    , saved : Bool
    , error : Maybe String
    }


type Msg
    = EditClicked
    | DisplayNameChanged String
    | UnitsChanged String
    | PhoneChanged String
    | FirstDayChanged String
    | SaveClicked
    | SaveResult (Result () ())
    | CancelClicked


init : User -> Profile -> Model
init _ profile =
    { displayName = Maybe.withDefault "" profile.displayName
    , preferredUnits = profile.preferredUnits
    , phoneNumber = Maybe.withDefault "" profile.phoneNumber
    , firstDayOfWeek =
        case profile.firstDayOfWeek of
            Time.Mon ->
                "monday"

            _ ->
                "sunday"
    , editing = False
    , loading = False
    , saved = False
    , error = Nothing
    }


update : Msg -> Model -> Model
update msg model =
    case msg of
        EditClicked ->
            { model | editing = True, saved = False }

        DisplayNameChanged s ->
            { model | displayName = s }

        UnitsChanged s ->
            { model | preferredUnits = s }

        PhoneChanged s ->
            { model | phoneNumber = s }

        FirstDayChanged s ->
            { model | firstDayOfWeek = s }

        SaveClicked ->
            { model | loading = True, error = Nothing }

        SaveResult (Ok _) ->
            { model | loading = False, editing = False, saved = True }

        SaveResult (Err _) ->
            { model | loading = False, error = Just "Failed to save. Please try again." }

        CancelClicked ->
            { model | editing = False }


view : User -> Model -> Html Msg
view user model =
    div [ class "profile-page" ]
        [ h2 [ class "profile-title" ] [ text "Profile" ]
        , case model.error of
            Just err ->
                div [ class "form-error" ] [ text err ]

            Nothing ->
                text ""
        , if model.saved then
            div [ class "form-success" ] [ text "Profile saved." ]

          else
            text ""
        , div [ class "profile-section" ]
            [ h3 [] [ text "Account" ]
            , p [] [ text ("Email: " ++ user.email) ]
            ]
        , div [ class "profile-section" ]
            [ h3 [] [ text "Personal" ]
            , div [ class "form-group" ]
                [ label [ class "form-label" ] [ text "Display Name" ]
                , input
                    [ class "form-input"
                    , type_ "text"
                    , value model.displayName
                    , disabled (not model.editing)
                    , placeholder "Your name"
                    , onInput DisplayNameChanged
                    ]
                    []
                ]
            , div [ class "form-group" ]
                [ label [ class "form-label" ] [ text "Phone Number (for SMS login)" ]
                , input
                    [ class "form-input"
                    , type_ "tel"
                    , value model.phoneNumber
                    , disabled (not model.editing)
                    , placeholder "+15551234567"
                    , onInput PhoneChanged
                    ]
                    []
                ]
            ]
        , div [ class "profile-section" ]
            [ h3 [] [ text "Preferences" ]
            , div [ class "form-group" ]
                [ label [ class "form-label" ] [ text "Units" ]
                , div [ class "radio-group" ]
                    [ label [ class "radio-label" ]
                        [ input [ type_ "radio", value "metric", Html.Attributes.checked (model.preferredUnits == "metric"), disabled (not model.editing), onClick (UnitsChanged "metric") ] []
                        , text " Metric"
                        ]
                    , label [ class "radio-label" ]
                        [ input [ type_ "radio", value "imperial", Html.Attributes.checked (model.preferredUnits == "imperial"), disabled (not model.editing), onClick (UnitsChanged "imperial") ] []
                        , text " Imperial"
                        ]
                    ]
                ]
            , div [ class "form-group" ]
                [ label [ class "form-label" ] [ text "First Day of Week" ]
                , div [ class "radio-group" ]
                    [ label [ class "radio-label" ]
                        [ input [ type_ "radio", value "sunday", Html.Attributes.checked (model.firstDayOfWeek == "sunday"), disabled (not model.editing), onClick (FirstDayChanged "sunday") ] []
                        , text " Sunday"
                        ]
                    , label [ class "radio-label" ]
                        [ input [ type_ "radio", value "monday", Html.Attributes.checked (model.firstDayOfWeek == "monday"), disabled (not model.editing), onClick (FirstDayChanged "monday") ] []
                        , text " Monday"
                        ]
                    ]
                ]
            ]
        , div [ class "form-actions" ]
            (if model.editing then
                [ button [ class "btn btn--primary", onClick SaveClicked, disabled model.loading ]
                    [ text
                        (if model.loading then
                            "Saving…"

                         else
                            "Save"
                        )
                    ]
                , button [ class "btn btn--ghost", onClick CancelClicked ] [ text "Cancel" ]
                ]

             else
                [ button [ class "btn btn--ghost", onClick EditClicked ] [ text "Edit" ] ]
            )
        ]
